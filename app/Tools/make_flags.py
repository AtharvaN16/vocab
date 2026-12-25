import json
import pathlib
import re
import sys

COLOURS = {
    "#d80027": "#d23c46", "#a2001d": "#d23c46", "#ffda44": "#f0bd45", "#0052b4": "#2f58b8", "#338af3": "#2f58b8",
    "#eee": "#dadada", "#6da544": "#3f8f5c", "#ff9811": "#e8893c", "#333": "#474747", "#acabb1": "#7d7d7d",
}
FLAGS = ["de", "england", "es", "fr", "gr", "in", "it", "kr", "nl", "non", "us", "va"]


def main():
    source, assets = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    folder = assets / "Flags"
    folder.mkdir(exist_ok=True)
    info = {"info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(info, indent=2) + "\n")
    for name in FLAGS:
        svg = (source / f"{name}.svg").read_text()
        body = re.search(r'<g mask="url\(#a\)">(.*)</g></svg>', svg, re.S)[1]
        body = re.sub(r"#[0-9a-f]{3,6}\b", lambda m: COLOURS[m[0]], body)
        image = folder / f"flag-{name}.imageset"
        image.mkdir(exist_ok=True)
        (image / f"flag-{name}.svg").write_text(
            f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 512 512">{body}</svg>\n')
        (image / "Contents.json").write_text(json.dumps({
            "images": [{"filename": f"flag-{name}.svg", "idiom": "universal"}],
            "properties": {"preserves-vector-representation": True}, **info}, indent=2) + "\n")
    print(f"{len(FLAGS)} flags written")


if __name__ == "__main__":
    main()
