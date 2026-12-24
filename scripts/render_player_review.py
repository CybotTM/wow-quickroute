#!/usr/bin/env python3
"""Render actual addon controls with a documented simulated character/locale.

The temporary staged addon copy sets deDE for Localization.lua so login-created
QuickRoute frames render in German, while native simulator labels retain enUS.
ATT presence and an empty currency list are explicit fixtures.
"""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess

HIDE_STRAY_HUD = """
        QR_DOC.HideOverlapping({
            "PlayerFrame", "TargetFrame", "PartyFrame", "CompactRaidFrameManager",
            "GameMenuFrame", "PlayerCastingBarFrame", "PaladinPowerBarFrame",
            "ClassNameplateBarPaladinFrame", "PlayerFrameBottomManagedFramesContainer",
            "PetFrame", "TotemFrame",
        })
"""

VIEWS = {
    "map-flyout": ("QRWorldMapFlyout", """
        QR.WorldMapIntegration:ShowFlyout()
        QR.WorldMapIntegration.flyout:SetScale(1.3)
        QR.WorldMapIntegration.flyout:ClearAllPoints()
        QR.WorldMapIntegration.flyout:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    """, 440, 340),
    "settings": ("SettingsPanel", 'SlashCmdList["QR"]("settings")', 1600, 1000, "960x764+320+96"),
    "teleports-small": ("", HIDE_STRAY_HUD + """
        QR.db.availabilityFilter = "all"
        QR.db.atlasFilter = "all"
        QR.db.atlasView = "tiles"
        QR.db.windowScale = 1.5
        QR.TeleportPanel:SetView("tiles")
        QR.TeleportPanel.availabilityFilter = "all"
        QR.TeleportPanel:Show()
        QR_DOC.Reposition()
    """, 1366, 768),
    "acquisition-vendor": ("QuickRouteAcquisitionFrame", """
        AllTheThings = { CreatePopoutForSearch = function() return true end }
        QR.TeleportPanel:ShowAcquisitionHelp({
            id = 46874, isSpell = false, data = QR.TeleportItemsData[46874],
        })
    """, 500, 410),
    "acquisition-unknown": ("QuickRouteAcquisitionFrame", """
        AllTheThings = { CreatePopoutForSearch = function() return true end }
        QR.TeleportPanel:ShowAcquisitionHelp({
            id = 140192, isSpell = false, data = QR.TeleportItemsData[140192],
        })
    """, 500, 410),
    "currency-empty": ("QRDestSearchDropdown", """
        QR.ServiceRouter.GetKnownCurrencies = function()
            return {{currencyID = 2003, name = "Vorräte der Dracheninseln"}}
        end
        QR.ServiceRouter.GetCurrencyLocations = function() return {} end
        QR.ServiceRouter.GetCurrencyName = function() return "Vorräte der Dracheninseln" end
        QR.DestinationSearch:ShowCurrencyDropdown()
        QR.DestinationSearch:SelectResult({currencyID = 2003, selectCurrency = true})
        QR.DestinationSearch.frame:ClearAllPoints()
        QR.DestinationSearch.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    """, 520, 500),
}

VIEWS["wayfinder"] = ("QRDestSearchDropdown", 'QR.DestinationSearch:Show()', 520, 500)


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def source_state(directory):
    commit = subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=directory, text=True
    ).strip()
    try:
        patch = subprocess.check_output(
            ["git", "diff", "HEAD", "--binary"], cwd=directory, stderr=subprocess.DEVNULL
        )
    except subprocess.CalledProcessError:
        # Partial/pruned worktrees may lack base blobs for modified files;
        # hash the working-tree bytes of git-reported modified paths instead.
        status = subprocess.check_output(
            ["git", "status", "--porcelain", "-z"], cwd=directory
        ).decode()
        manifest = hashlib.sha256()
        for entry in sorted(e for e in status.split("\0") if e):
            rel = entry[3:]
            p = directory / rel
            manifest.update(entry.encode() + b"\0")
            if p.is_file():
                manifest.update(digest(p).encode())
            manifest.update(b"\n")
        return commit, manifest.hexdigest()
    return commit, hashlib.sha256(patch).hexdigest()


def content_digest(root, paths):
    """Hash named input files, including files Git does not track yet."""
    manifest = hashlib.sha256()
    for path in sorted(paths):
        manifest.update(path.relative_to(root).as_posix().encode() + b"\0")
        manifest.update(digest(path).encode() + b"\n")
    return manifest.hexdigest()


def render_inputs(repo):
    addon = content_digest(repo, (p for p in (repo / "QuickRoute").rglob("*") if p.is_file()))
    fixtures = content_digest(repo, [
        repo / "scripts" / name for name in (
            "render_player_review.py", "render_att_review.py",
            "render_feature_review.py", "render_gallery_review.py",
        )
    ] + [repo / "screenshots/seeds" / name for name in ("common.lua", "graph.lua")])
    return addon, fixtures


# Exercise covering windows without filtering away UIParent-owned cast buttons.
for scene, action in {
    "overlap-help": """
        QR.TeleportPanel:ShowAcquisitionHelp({
            id = 46874, isSpell = false, data = QR.TeleportItemsData[46874],
        })
    """,
    "overlap-settings": 'SlashCmdList["QR"]("settings")',
    "overlap-menu": """
        QR.db.routeViewMode = "window"
        QR.MainFrame:Show("route")
        if QR.UI and QR.UI.frame and QR.UI.frame.moreMenu then
            QR.UI.frame.moreMenu:Show()
        end
    """,
}.items():
    VIEWS[scene] = ("", VIEWS["teleports-small"][1] + action, 1366, 768)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sim-root", type=Path, required=True)
    parser.add_argument("--wow-install", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--view", choices=VIEWS)
    args = parser.parse_args()
    repo = Path(__file__).resolve().parents[1]
    sim = args.sim_root.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    versions = [line.split(":", 1)[1].strip()
                for line in (repo / "QuickRoute/QuickRoute.toc").read_text().splitlines()
                if line.startswith("## Version:")]
    if len(versions) != 1 or not all(part.isdigit() for part in versions[0].split(".")):
        parser.error("The addon TOC must contain one numeric version")
    initial_inputs = render_inputs(repo)
    binary = sim / "target/release/wow-sim"

    addon_root = output / "addons"
    addon_root.mkdir(exist_ok=True)
    addon_stage = addon_root / "QuickRoute"
    if addon_stage.is_symlink() or addon_stage.is_file():
        addon_stage.unlink()
    elif addon_stage.exists():
        shutil.rmtree(addon_stage)
    shutil.copytree(repo / "QuickRoute", addon_stage)
    loc_file = addon_stage / "Localization.lua"
    loc_file.write_text(
        'local GetLocale = function() return "deDE" end\n' + loc_file.read_text()
    )
    sim_tex_src = sim / "Interface/AddOns/SimCommands/textures"
    sim_cmd_dst = addon_root / "SimCommands"
    if sim_cmd_dst.is_symlink() or sim_cmd_dst.is_file():
        sim_cmd_dst.unlink()
    if sim_tex_src.is_dir():
        # Stage only SimCommands/textures so the minimap placeholder loads
        # without loading SimCommands.lua (which opens the command palette).
        sim_cmd_dst.mkdir(exist_ok=True)
        sim_tex_dst = sim_cmd_dst / "textures"
        if sim_tex_dst.is_symlink() or sim_tex_dst.is_file():
            sim_tex_dst.unlink()
        elif sim_tex_dst.exists():
            shutil.rmtree(sim_tex_dst)
        sim_tex_dst.symlink_to(sim_tex_src, target_is_directory=True)
    env = os.environ.copy()
    env["WOW_INSTALL_PATH"] = str(args.wow_install.resolve())
    env["WOW_SIM_ADDONS_PATH"] = str(addon_root)
    env.setdefault("WOW_SIM_LOAD_OUT_OF_DATE_ADDONS", "1")

    seeds = repo / "screenshots/seeds"
    common = (seeds / "common.lua").read_text() + "\n" + (seeds / "graph.lua").read_text()
    locale = f"""
local t0 = GetTime(); while GetTime() - t0 < 2.6 do end
local QR = QR_DOC.FindQR()
assert(QR and QR.version == "{versions[0]}", "Rendered addon version differs from the current TOC")
"""
    for name, view_spec in VIEWS.items():
        frame, action, width, height, crop = (*view_spec, None)[:5]
        if args.view and name != args.view:
            continue
        if render_inputs(repo) != initial_inputs:
            raise SystemExit("Render inputs changed during this run; restart with a stable source tree")
        addon_commit, addon_patch = source_state(repo)
        sim_commit, sim_patch = source_state(sim)
        binary_hash = digest(binary)
        seed = output / ("qr-combined-" + name + ".lua")
        seed.write_text(common + "\n" + locale + """
QR_DOC.OpenView(function()
""" + action + f"""
    for _, button in ipairs(QR.SecureButtons.pool) do
        local target = button._qrStepFrame
        if button.inUse and target then
            assert(not button:IsUsingParentLevel(), "Secure overlay still draws at its UIParent level")
            assert(button:GetFrameStrata() == target:GetFrameStrata(), "Secure overlay strata differs from its target")
            assert(button:GetFrameLevel() > target:GetFrameLevel(), "Secure overlay is behind its target")
        end
    end
    A_Print("QR_RENDER_COMPLETE:{name}")
end)
""")
        image = output / ("qr-combined-" + name + ".webp")
        log_path = output / ("qr-combined-" + name + ".log")
        image.unlink(missing_ok=True)
        image.with_suffix(".provenance.txt").unlink(missing_ok=True)
        command = [
            str(sim / "target/release/wow-sim"), "--no-saved-vars",
            "--addons-path", str(addon_root),
            "--exec-lua", "@" + str(seed), "screenshot", "--output", str(image),
            "--width", str(width), "--height", str(height), "--quality", "95",
            "--dump-tree", frame or "QuickRouteMainFrame",
        ]
        if frame:
            command.extend(["--filter", frame])
        if crop:
            command.extend(["--crop", crop])
        with log_path.open("w") as log:
            subprocess.run(command, cwd=sim, env=env, stdout=log,
                           stderr=subprocess.STDOUT, check=True, timeout=180)
        log_text = log_path.read_text()
        if (not image.exists() or log_text.count("QR_RENDER_COMPLETE:" + name) != 1
                or any(marker in log_text for marker in (
                "[exec-lua] error:", "stack traceback:", "Lua error:"))):
            image.unlink(missing_ok=True)
            raise SystemExit("Invalid render; inspect " + str(log_path))
        if (render_inputs(repo) != initial_inputs or digest(binary) != binary_hash
                or source_state(sim) != (sim_commit, sim_patch)):
            image.unlink(missing_ok=True)
            raise SystemExit("Render inputs changed during capture; restart with stable inputs")
        image.with_suffix(".provenance.txt").write_text(
            f"View: {name}\nAddon version: {versions[0]}\n"
            f"Addon commit: {addon_commit}\nAddon working diff SHA256: {addon_patch}\n"
            f"Addon content SHA256: {initial_inputs[0]}\nRenderer inputs SHA256: {initial_inputs[1]}\n"
            f"Simulator commit: {sim_commit}\nSimulator working diff SHA256: {sim_patch}\n"
            f"Simulator binary SHA256: {binary_hash}\n"
            f"Lua scene SHA256: {digest(seed)}\nImage SHA256: {digest(image)}\n"
        )
        print(name + ": " + str(image), flush=True)


if __name__ == "__main__":
    main()
