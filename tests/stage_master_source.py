"""Stage companion task code for manual_master_timing on the lab Mac.

Supply the two tasks directories and a new scratch directory. The harness
copies its stimulus inputs privately. The links here still point to study
materials, so never use this tree to bake or edit stimuli.
"""

import argparse
from pathlib import Path
from shutil import copy2


def stage(code, materials, destination):
    if not (code / "vis_ss" / "vis_ss_trial.m").is_file():
        raise ValueError("Supply the companion tasks directory.")
    if not (materials / "vis_ss" / "stimuli").is_dir():
        raise ValueError("Supply the master tasks directory with stimuli.")
    if any(p in destination.parents for p in (code, materials)):
        raise ValueError("Stage outside both source trees.")
    destination.mkdir()
    root = destination / "_master" / "tasks"
    root.mkdir(parents=True)
    for name, parent in (("_packages", destination), ("batteries", root.parent)):
        source = materials.parents[1 if name == "_packages" else 0] / name
        if source.is_dir():
            (parent / name).symlink_to(source, target_is_directory=True)
    for task in sorted(materials.iterdir()):
        if not task.is_dir() or task.name.startswith("."):
            continue
        out = root / task.name
        out.mkdir()
        scripts = sorted((code / task.name).glob("*.m"))
        if not scripts and any(task.glob("*.m")):
            raise ValueError(f"No companion source for {task.name}")
        for script in scripts:
            copy2(script, out / script.name)
        for item in task.iterdir():
            if item.suffix.lower() == ".m" or item.name.startswith("."):
                continue
            (out / item.name).symlink_to(item, target_is_directory=item.is_dir())
    return root


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("code", type=Path)
    parser.add_argument("materials", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    print(stage(args.code.resolve(), args.materials.resolve(), args.destination.resolve()))
