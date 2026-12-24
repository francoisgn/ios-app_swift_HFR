#!/usr/bin/env python3
"""Build the two README diagrams of HFR β as .excalidraw files (light + dark).

Usage: python3 gen.py OUTDIR
Writes functional (a member's path through the app) and architecture (what
the app is made of), each as NAME.excalidraw and NAME-dark.excalidraw.
Layout as code: fixed coordinates, fixed seeds, so a second run gives the
same files. The code each box follows is listed in README.md.
"""

import json
import random
import sys

LIGHT = {"bg": "#ffffff", "ink": "#1e1e1e", "muted": "#6b737c", "claude": "#d97757", "stop": "#c92a2a"}
DARK = {"bg": "#0d1117", "ink": "#d0d7de", "muted": "#8b949e", "claude": "#d97757", "stop": "#ff8787"}
# light fill -> dark fill (same hue, low luminance)
FILLS = {
    "blue": ("#a5d8ff", "#1b3a57"),
    "green": ("#b2f2bb", "#1d4428"),
    "teal": ("#c3fae8", "#143f37"),
    "red": ("#ffc9c9", "#562525"),
    "violet": ("#d0bfff", "#35275c"),
    "yellow": ("#ffec99", "#4a3f12"),
    "claude": ("#f9d9cb", "#5c2f1f"),
    "gray": ("#e9ecef", "#262c33"),
    "none": ("transparent", "transparent"),
}
EXCALIFONT = 5
CHAR_W = 0.5  # average glyph width / font size, enough to size free text


class Scene:
    def __init__(self, dark):
        self.dark = dark
        self.pal = DARK if dark else LIGHT
        self.els = []
        self.n = 0
        self.rnd = random.Random(42)

    def _base(self, kind, x, y, w, h, **kw):
        self.n += 1
        el = {
            "id": f"{kind[:2]}{self.n}",
            "type": kind,
            "x": x,
            "y": y,
            "width": w,
            "height": h,
            "angle": 0,
            "strokeColor": self.pal["ink"],
            "backgroundColor": "transparent",
            "fillStyle": "solid",
            "strokeWidth": 2,
            "strokeStyle": "solid",
            "roughness": 1,
            "opacity": 100,
            "groupIds": [],
            "frameId": None,
            "roundness": None,
            "seed": self.rnd.randint(1, 2**31 - 1),
            "version": 1,
            "versionNonce": self.rnd.randint(1, 2**31 - 1),
            "isDeleted": False,
            "boundElements": [],
            "updated": 1,
            "link": None,
            "locked": False,
        }
        el.update(kw)
        self.els.append(el)
        return el

    def text(self, x, y, s, size=20, align="left", w=None, color=None, container=None, valign="top"):
        lines = s.split("\n")
        h = len(lines) * size * 1.25
        if w is None:
            w = max(len(line) for line in lines) * size * CHAR_W
        return self._base(
            "text",
            x,
            y,
            w,
            h,
            text=s,
            originalText=s,
            fontSize=size,
            fontFamily=EXCALIFONT,
            textAlign=align,
            verticalAlign=valign,
            containerId=container,
            lineHeight=1.25,
            autoResize=True,
            strokeColor=self.pal.get(color, color) or self.pal["ink"],
        )

    def note(self, x, y, s, size=18, color="muted"):
        return self.text(x, y, s, size=size, color=color)

    def box(self, x, y, w, h, label="", fill="gray", size=20, dashed=False, ellipse=False, stroke=None, width=2):
        el = self._base(
            "ellipse" if ellipse else "rectangle",
            x,
            y,
            w,
            h,
            backgroundColor=FILLS[fill][1 if self.dark else 0],
            strokeStyle="dashed" if dashed else "solid",
            strokeWidth=width,
            strokeColor=self.pal.get(stroke, stroke) or self.pal["ink"],
            roundness=None if ellipse else {"type": 3},
        )
        if label:
            th = (label.count("\n") + 1) * size * 1.25
            t = self.text(
                x + 6, y + (h - th) / 2, label, size=size, align="center", w=w - 12, container=el["id"], valign="middle"
            )
            el["boundElements"].append({"type": "text", "id": t["id"]})
        return el

    def arrow(self, pts, both=False, dashed=False, start=None, end=None, color=None):
        x0, y0 = pts[0]
        rel = [[px - x0, py - y0] for px, py in pts]
        xs = [p[0] for p in rel]
        ys = [p[1] for p in rel]
        el = self._base(
            "arrow",
            x0,
            y0,
            max(xs) - min(xs),
            max(ys) - min(ys),
            points=rel,
            lastCommittedPoint=None,
            startArrowhead="arrow" if both else None,
            endArrowhead="arrow",
            elbowed=False,
            strokeStyle="dashed" if dashed else "solid",
            strokeColor=self.pal.get(color, color) or self.pal["ink"],
            roundness={"type": 2} if len(pts) == 2 else None,
            startBinding=None,
            endBinding=None,
        )
        for key, tgt in (("startBinding", start), ("endBinding", end)):
            if tgt is not None:
                el[key] = {"elementId": tgt["id"], "focus": 0, "gap": 4}
                tgt["boundElements"].append({"type": "arrow", "id": el["id"]})
        return el

    def doc(self):
        return {
            "type": "excalidraw",
            "version": 2,
            "source": "https://excalidraw.com",
            "elements": self.els,
            "appState": {"viewBackgroundColor": self.pal["bg"], "gridSize": None},
            "files": {},
        }


def functional(dark):
    """A member's path: sign in, browse, read, reply, with the checks along it."""
    s = Scene(dark)
    s.text(40, 20, "HFR β: how the forum reaches a member's iPhone", size=30)
    s.note(40, 66, "solid: in this repository · dashed: outside it")

    member = s.box(90, 112, 300, 96, "Forum member\niPhone or iPad", fill="blue", ellipse=True)
    back = s.box(560, 112, 330, 96, "Background check\nnew private messages,\nif notifications are allowed", fill="violet", size=19)
    signin = s.box(40, 276, 400, 84, "Sign in (reading works without)\nkept once the forum accepts it", fill="claude")
    browse = s.box(40, 412, 400, 84, "Browse\ncategories, favourites, messages", fill="claude")
    rules = s.box(40, 548, 400, 84, "Check: the member's lists\nposts of blocked members folded", fill="yellow")
    reader = s.box(40, 684, 400, 84, "Reader\nno web page script runs", fill="claude")
    images = s.box(620, 684, 270, 84, "Image loader\nsends no forum cookie", fill="teal")
    composer = s.box(40, 820, 400, 84, "Composer\ntext saved as a draft", fill="claude")
    send = s.box(40, 956, 400, 104, "Check, then send once\nsame account still signed in,\nnever sent again by itself", fill="yellow")
    ok = s.box(40, 1130, 400, 84, "Confirmed by the forum\nthe draft is removed", fill="green")
    ko = s.box(490, 1130, 400, 84, "Refused or not confirmed\nthe app says so, the text is kept", fill="red")
    forum = s.box(620, 276, 270, 356, "forum.hardware.fr\nHTML pages\nand forms", fill="gray", dashed=True)

    s.arrow([(560, 160), (390, 160)], start=back, end=member)
    s.text(420, 128, "notification", size=18)
    s.arrow([(755, 276), (755, 208)], start=forum, end=back)
    s.text(768, 230, "unread count", size=18)
    s.arrow([(240, 208), (240, 276)], start=member, end=signin)
    s.arrow([(440, 318), (620, 318)], both=True, start=signin, end=forum)
    s.text(504, 286, "login", size=18)
    s.arrow([(240, 360), (240, 412)], start=signin, end=browse)
    s.arrow([(620, 454), (440, 454)], start=forum, end=browse)
    s.text(462, 396, "pages, turned\ninto native lists", size=18)
    s.arrow([(240, 496), (240, 548)], start=browse, end=rules)
    s.text(254, 510, "opens a topic", size=18)
    s.arrow([(620, 590), (440, 590)], start=forum, end=rules)
    s.text(478, 558, "topic page", size=18)
    s.arrow([(240, 632), (240, 684)], start=rules, end=reader)
    s.arrow([(620, 726), (440, 726)], start=images, end=reader)
    s.text(500, 694, "images", size=18)
    s.arrow([(240, 768), (240, 820)], start=reader, end=composer)
    s.text(254, 782, "replies", size=18)
    s.arrow([(240, 904), (240, 956)], start=composer, end=send)
    s.arrow([(440, 1008), (930, 1008), (930, 454), (890, 454)], both=True, start=send, end=forum)
    s.text(560, 976, "the reply, then the forum's answer", size=18)
    s.arrow([(240, 1060), (240, 1130)], start=send, end=ok)
    s.arrow([(400, 1060), (400, 1095), (690, 1095), (690, 1130)], start=send, end=ko)
    return s.doc()


def architecture(dark):
    """The app, the engine's modules, what checks them, and what is outside the repository."""
    s = Scene(dark)
    s.text(40, 20, "HFR β: what it is made of", size=30)
    s.note(40, 66, "solid: in this repository · dashed: outside it · arrow in the engine: depends on")

    app = s.box(60, 112, 580, 104, "App/\nthe iOS app, in SwiftUI\nscreens, reader, composer, themes", fill="claude")
    kit = s.box(40, 276, 620, 494, fill="none", stroke="muted")
    s.text(60, 288, "Packages/HFRKit: the engine, no interface code", size=22, color="muted")
    storage = s.box(60, 330, 170, 264, "HFRStorage\non the device:\nsettings,\ndrafts,\nmember lists,\nKeychain", fill="teal", size=19)
    client = s.box(270, 330, 370, 84, "HFRClient\nmulti-step flows: login, posting", fill="blue", size=19)
    parsing = s.box(270, 490, 170, 104, "HFRParsing\nforum HTML\nto models", fill="blue", size=19)
    network = s.box(470, 490, 170, 104, "HFRNetwork\nrequests,\nsessions", fill="blue", size=19)
    models = s.box(60, 666, 580, 84, "HFRModels\nvalues shared by every module", fill="blue")
    tests = s.box(60, 836, 580, 104, "Tests, tooling/ and scripts/\nparsers checked on real forum pages,\nanonymized", fill="green")
    ci = s.box(60, 1006, 580, 84, ".github/workflows/\nlint, tests and security scans on a ready pull request", fill="green")

    forum = s.box(760, 490, 200, 104, "forum\n.hardware.fr", fill="gray", dashed=True)
    services = s.box(760, 330, 200, 104, "Community\nand media\nservices", fill="gray", dashed=True)
    legacy = s.box(760, 836, 200, 104, "Super HFR+\nlegacy app\n(other repository)", fill="gray", dashed=True, size=19)
    cloud = s.box(760, 112, 200, 104, "Xcode Cloud\nTestFlight\nbuilds", fill="gray", dashed=True, size=19)

    s.arrow([(350, 216), (350, 276)], start=app, end=kit)
    s.text(364, 234, "uses", size=18)
    s.arrow([(640, 164), (760, 164)], start=app, end=cloud)
    s.text(674, 112, "beta\nbranch", size=18)
    s.arrow([(355, 414), (355, 490)], start=client, end=parsing)
    s.arrow([(555, 414), (555, 490)], start=client, end=network)
    s.arrow([(455, 414), (455, 666)], start=client, end=models)
    s.arrow([(145, 594), (145, 666)], start=storage, end=models)
    s.arrow([(355, 594), (355, 666)], start=parsing, end=models)
    s.arrow([(555, 594), (555, 666)], start=network, end=models)
    s.arrow([(640, 542), (760, 542)], both=True, start=network, end=forum)
    s.text(676, 550, "HTTPS", size=18)
    s.arrow([(640, 510), (700, 510), (700, 382), (760, 382)], both=True, start=network, end=services)
    s.arrow([(350, 836), (350, 770)], start=tests, end=kit)
    s.text(364, 790, "check", size=18)
    s.arrow([(760, 888), (640, 888)], start=legacy, end=tests)
    s.text(652, 834, "reference\nresults", size=18)
    s.arrow([(350, 1006), (350, 940)], start=ci, end=tests)
    s.text(364, 962, "runs", size=18)
    return s.doc()


def main():
    out = sys.argv[1]
    for name, fn in (("functional", functional), ("architecture", architecture)):
        for dark, suffix in ((False, ""), (True, "-dark")):
            with open(f"{out}/{name}{suffix}.excalidraw", "w") as f:
                json.dump(fn(dark), f, indent=1)
                f.write("\n")


if __name__ == "__main__":
    main()
