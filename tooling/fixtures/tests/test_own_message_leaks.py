"""What `check` must catch on its own for a page with an operator account's message (#1205): one test per way round it.

Synthetic pages of `test_own_message` (topic 123456, messages 7000001+), invented names. The verifier tests edit an
anonymized page by hand, as a page captured or edited another way would be; the last class runs the anonymizer.
"""
import json
import os
import sys
import tempfile
import unittest
import urllib.parse

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import anonymize as A  # noqa: E402
import publish as P  # noqa: E402
import test_own_message as base  # noqa: E402
from test_followed_lists import page as list_page, row as list_row  # noqa: E402

TOPIC, HOST = base.TOPIC, "https://forum.hardware.fr"
FAKE = "9900101"


def upper(s):
    return urllib.parse.quote(s, safe="")


def lower(s):
    return "".join(c if c.isalnum() or c in "_.-~" else "%%%02x" % ord(c) for c in s)


def hex_entities(s):
    return "".join(c if c.isalnum() else "&#x%x;" % ord(c) for c in s)


# Every way a query or a path can be written inside another link. `(topic, page)` in, the text of the link out.
def query(topic, page, sep="&"):
    return sep.join(("/forum2.php?config=hfr.inc", "cat=25", "post=%s" % topic, "page=%d" % page))


def path(topic, page):
    return "/hfr/apple/%s-sujet_%s_%d.htm" % ("own-topic-subject" if topic == FAKE else "velo-qzwx", topic, page)


ENCODED = {
    "query_upper": lambda t, p: "/x?u=" + upper(query(t, p)),
    "query_lower": lambda t, p: "/x?u=" + lower(query(t, p)),
    "query_twice": lambda t, p: "/x?u=" + upper(upper(query(t, p))),
    "query_three_times": lambda t, p: "/x?u=" + upper(lower(upper(query(t, p)))),
    "query_encoded_amp": lambda t, p: "/x?u=" + upper(query(t, p, "&amp;")),
    "query_encoded_amp_lower_twice": lambda t, p: "/x?u=" + lower(lower(query(t, p, "&amp;"))),
    "query_in_html": lambda t, p: "/x?a=1&amp;u=" + upper(query(t, p)) + "&amp;b=0",
    "query_topic_id": lambda t, p: "/x?u=" + upper("/a.php?topic_id=%s&page=%d" % (t, p)),
    "query_page_first": lambda t, p: "/x?u=" + upper("/forum2.php?page=%d&cat=25&post=%s" % (p, t)),
    "query_with_space": lambda t, p: "/x?u=" + upper("/forum2.php?post=%s&word=a b&page=%d" % (t, p)),
    "path_upper": lambda t, p: "/x?u=" + upper(HOST + path(t, p)),
    "path_lower_twice": lambda t, p: "/x?u=" + lower(lower(HOST + path(t, p))),
    "path_answer": lambda t, p: "/x?u=" + upper("/hfr/apple/repondre-%s-%d.htm#formulaire" % (t, p)),
}
# Forms the cut cannot write back byte for byte: it refuses them, and so does the check.
MIXED = {
    "query_mixed_case": lambda t, p: "/x?u=" + upper("/forum2.php?") + lower(query(t, p).split("?")[1]),
    "query_half_encoded": lambda t, p: "/x?u=" + "/forum2.php%%3Fpost=%s%%26page=%d" % (t, p),
    "query_entities": lambda t, p: hex_entities(query(t, p)),
    "query_encoded_letter": lambda t, p: "/forum2.php?post=%s&amp;%%70age=%d" % (t, p),
    "query_named_entity": lambda t, p: "/forum2.php?post=%s&amp;page&equals;%d" % (t, p),
    "query_json_escapes": lambda t, p: "\\/forum2.php?post=%s\\u0026page=%d" % (t, p),
    "query_js_unescape": lambda t, p: "/forum2.php?post=%s%%u0026page=%d" % (t, p),
    "query_amp_without_semicolon": lambda t, p: "/forum2.php?post=%s&amppage=%d" % (t, p),
    "path_encoded_underscore": lambda t, p: path(t, p).replace("_", "%5F"),
}


def reasons(text):
    return [r for _l, _c, r in A.Anonymizer(A.Config()).findings(text) if "own-" in r]


class LinkTests(unittest.TestCase):
    """Security finding of #1183: an encoded link kept its page number, and the check accepted it."""

    def test_check_reads_every_encoding(self):
        good = base.anonymize(base.topic_page())
        for name, link in dict(ENCODED, **MIXED).items():
            for where, text in {
                "page": lambda p, u=link: good.replace("</body>", '<a href="%s"></a></body>' % u(FAKE, p)),
                "crypt": lambda p, u=link: good.replace("</body>", '<i class="%s"></i></body>' % base.crypt(u(FAKE, p))),
                "meta": lambda p, u=link: json.dumps({"id": "X1", "url": HOST + "/", "note": "from " + u(FAKE, p)}),
            }.items():
                with self.subTest(name, where=where):
                    self.assertEqual(reasons(text(3)), [])
                    self.assertNotEqual(reasons(text(12)), [])

    def test_check_reads_an_encoded_real_topic_or_message(self):
        good = base.anonymize(base.topic_page())
        for name, link in dict(ENCODED, **MIXED).items():
            with self.subTest(name):
                self.assertNotEqual(reasons(good.replace("</body>", '<a href="%s"></a></body>' % link("4321", 3))), [])
        for name, tail in {"numreponse": "numreponse=7001", "firstnum": "firstnum=7001", "fragment": "x=1#t7001",
                           "dep": "dep=80", "ref": "ref=17"}.items():
            link = "/x?u=" + upper(query(FAKE, 3) + "&" + tail)
            with self.subTest(name):
                self.assertNotEqual(reasons(good.replace("</body>", '<a href="%s"></a></body>' % link)), [])

    def test_other_forms_of_a_topic_link(self):
        good = base.anonymize(base.topic_page())
        for name, url in {
            "rest": "/api/forums/hardwarefr/categories/25/topics/%s/posts/?page=%d&results_per_page=40",
            "topic_id": "/api/x.php?topic_id=%s&page=%d",
            "numeropost": "/user/vote.php?numeropost=%s&page=%d",
            "raw_space": "/transsearch.php?post=%s&spseudo=a b&page=%d",
            "path_without_slug": "/hfr/apple/sujet_%s_%d.htm",
        }.items():
            for encode in (str, upper):
                link = '<a href="%s"></a></body>'
                with self.subTest(name, encoded=encode is upper):
                    if name != "path_without_slug":  # a slug is always written: the bare form is not the cut's
                        self.assertEqual(reasons(good.replace("</body>", link % encode(url % (FAKE, 3)))), [])
                    self.assertNotEqual(reasons(good.replace("</body>", link % encode(url % (FAKE, 12)))), [])
                    self.assertNotEqual(reasons(good.replace("</body>", link % encode(url % ("4321", 3)))), [])

    def test_page_in_the_words_of_a_meta(self):
        meta = '{"url": "%s", "note": "own message on %%s"}' % (HOST + path(FAKE, 3))
        self.assertEqual(reasons(meta % "a later page"), [])
        self.assertNotEqual(reasons(meta % "page 12"), [])

    def test_encoded_edit_link_on_another_page(self):
        """An edit link names an own message wherever it is, encoded twice too."""
        edit = "/x?u=" + upper(upper("/hfr/apple/editer-4321-7001-12.htm"))
        self.assertNotEqual(reasons('<a href="%s">e</a>' % edit), [])
        self.assertNotEqual(reasons(json.dumps({"url": HOST + edit})), [])

    def test_cut_rewrites_or_refuses(self):
        for name, link in ENCODED.items():
            with self.subTest(name):
                out = self.publish_note(link(TOPIC, 5))
                if name == "query_with_space":
                    self.assertIn("page%3D3", out)
                else:
                    self.assertIn(link(FAKE, 3), out)
        for name, link in MIXED.items():
            with self.subTest(name), self.assertRaises(A.AnonymizeError):
                self.publish_note(link(TOPIC, 5))

    def test_cut_rewrites_a_link_of_the_page(self):
        raw = base.topic_page().replace("</body>", '<a href="%s">Recherche</a></body>')
        for name in ("query_upper", "query_twice", "query_encoded_amp", "path_lower_twice"):
            with self.subTest(name):
                out = base.anonymize(raw % ENCODED[name](TOPIC, 5))
                self.assertIn('href="%s"' % ENCODED[name](FAKE, 3), out)
                self.assertEqual(A.Anonymizer(base.CONFIG).findings(out), [])

    def test_cut_rewrites_a_request_body(self):
        anon = A.Anonymizer(base.CONFIG)
        anon.anonymize(base.edit_form())
        out = anon.redact_text("cat=25&post=%s&page=5&numreponse=7000002&parents=6999990&content_form=a+b" % TOPIC)
        self.assertEqual(out, "cat=25&post=9900101&page=3&numreponse=9919000002&parents=9919000000&content_form=Text+removed.")
        self.assertNotEqual(reasons(json.dumps({"url": HOST + "/bdd.php", "request_body": out.replace("page=3", "page=5")})), [])
        with self.assertRaises(A.AnonymizeError):  # a message that the cut removed, in a second field
            anon.redact_text("cat=25&post=%s&numreponse=7000002&numrep=7000009" % TOPIC)

    @staticmethod
    def publish_note(link):
        anon = A.Anonymizer(base.CONFIG)
        anon.anonymize(base.topic_page())
        return anon.anonymize_meta({"note": "from " + link})["note"]


def js(form):
    """A writer of JavaScript escapes for the characters that make a link."""
    return lambda link: "".join(form(ord(c)) if c in "=&?_/" else c for c in link)


ESCAPES = {
    "u4": js(lambda n: "\\u%04x" % n), "x2": js(lambda n: "\\x%02X" % n), "braces": js(lambda n: "\\u{%x}" % n),
    "braces_padded": js(lambda n: "\\u{0000%x}" % n), "octal": js(lambda n: "\\%03o" % n), "octal_short": js(lambda n: "\\%o" % n),
    "percent_u": js(lambda n: "%%u%04x" % n), "letter": lambda link: link.replace("page", "p\\age"),
    "doubled": lambda link: js(lambda n: "\\\\u%04x" % n)(link), "digits": lambda link: link.replace("page=", "page=\\u{30}"),
}
SPACED = "/transsearch.php?post=%s&word=a b&page=%d"


class EscapeTests(unittest.TestCase):
    """Review of #1205, round 1: JavaScript escapes, in the strings of a meta and in scripts, with a blank in the link or not."""
    REAL = r"(?<!\d)(?:57|64)(?!\d)|123456|7000\d{3}|[Vv]elo|[Qq]zwx"

    def publish(self, link, where):
        """The two files `publish_one` writes, decoded, or None when it refuses."""
        page, meta = base.topic_page(page=57, last_page=64), {"id": "X1", "account": "user1", "url": HOST + path(TOPIC, 57)}
        if where == "script":
            page = page.replace("<script>", "<script>var u='%s';" % link)
        elif where == "href":
            page = page.replace("</body>", '<a href="%s">Recherche</a></body>' % link)
        elif where == "redirects":
            meta["redirects"] = [{"status": 302, "location": link}]
        else:
            meta[where] = "from " + link if where == "note" else HOST + link
        with tempfile.TemporaryDirectory() as raw, tempfile.TemporaryDirectory() as dest:
            with open(os.path.join(raw, "X1.html"), "w", encoding="utf-8") as fh:
                fh.write(page)
            with open(os.path.join(raw, "X1.meta.json"), "w", encoding="utf-8") as fh:
                json.dump(meta, fh)
            entry = {"raw": "X1", "id": "X1", "slug": "x", "ext": "html", "private": False}
            try:
                if P.publish_one(A.Anonymizer(base.CONFIG), raw, dest, entry):
                    return None
            except A.AnonymizeError:
                return None
            written = []
            for name in sorted(os.listdir(dest)):
                with open(os.path.join(dest, name), encoding="utf-8") as fh:
                    written.append(fh.read())
        return "".join(written + [d for _p, _x, _l, d, _m in A.iter_tokens(written[0]) if d])

    def test_nothing_real_is_published(self):
        for name, escape in dict(ESCAPES, plain=str, percent=upper, percent_twice=lambda u: upper(upper(u))).items():
            for form in (query(TOPIC, 57), path(TOPIC, 57), SPACED % (TOPIC, 57)):
                for where in ("note", "final_url", "redirects", "script", "href"):
                    with self.subTest(name, link=form, where=where):
                        out = self.publish(escape(form), where)
                        if out is not None:
                            self.assertNotRegex(A._v_om_plain(out), self.REAL)

    def test_check_alone(self):
        good = base.anonymize(base.topic_page())
        for name, escape in ESCAPES.items():
            for form in (query(FAKE, 12), path(FAKE, 12), SPACED % (FAKE, 12), query("4321", 3)):
                if name == "letter" and form == path(FAKE, 12):
                    continue  # no `page` in it
                link = escape(form)
                for where, text in {
                    "note": json.dumps({"id": "X1", "url": HOST + path(FAKE, 3), "note": "from " + link}),
                    "note_alone": json.dumps({"id": "X1", "url": HOST + "/", "account": "user1", "note": "from " + escape(form)}),
                    "deep": json.dumps({"id": "X1", "url": HOST + path(FAKE, 3), "a": [{"b": link}]}),
                    "script": good.replace("<script>", "<script>var u='%s';" % link),
                }.items():
                    if where == "note_alone" and form == query("4321", 3):
                        continue  # another topic, with no page to tell whose message it held: read by the meta check
                    with self.subTest(name, link=form, where=where):
                        self.assertNotEqual(reasons(text), [])

    def test_cut_alone(self):
        """The first net on its own: the anonymizer rewrites a link with a blank, and stops at an escaped one."""
        anon = A.Anonymizer(base.CONFIG)
        anon.anonymize(base.topic_page())
        for blank in (" ", "\t"):
            note = anon.anonymize_meta({"note": "from " + (SPACED % (TOPIC, 57)).replace(" ", blank)})["note"]
            self.assertEqual(note, "from " + (SPACED % (FAKE, 3)).replace(" ", blank))
        for name, escape in ESCAPES.items():
            link = escape(SPACED % (TOPIC, 57))
            with self.subTest(name, where="note"), self.assertRaises(A.AnonymizeError):
                anon.anonymize_meta({"note": "from " + link})
            for quote in "'\"":
                with self.subTest(name, where="script", quote=quote), self.assertRaises(A.AnonymizeError):
                    base.anonymize(base.topic_page().replace("<script>", "<script>var u=%s%s%s;" % (quote, link, quote)))

    def test_check_reads_the_members_of_a_meta(self):
        good = {"id": "X1", "url": HOST + path(FAKE, 3), "status": 200}
        self.assertEqual(reasons(json.dumps(good)), [])
        for name, extra in {
            "field_list": {"request_fields": ["post=9900101", "page=57"]}, "field_map": {"request_fields": {"page": "57"}},
            "number": {"page": 57}, "key": {"x": {"/hfr/apple/own-topic-subject-sujet_9900101_57.htm": 1}},
            "escaped_key": {"x": {"/a.php?post\\u003d9900101\\u0026w=a b\\u0026page\\u003d57": 1}},
            "slug_template": {"url_template": "/hfr/apple/velo-qzwx-sujet_<post>_<page>.htm"},
            "slug_key": {"x": {"/hfr/apple/velo-qzwx-sujet_9900101_3.htm": 1}},
            "slug_note": {"note": "from velo-qzwx-sujet_9900101_3.htm"},
            "p_dot": {"note": "own message on p.57 of 64"}, "p_space": {"note": "own message, p 57"},
            "page_number_sign": {"note": "own message, page n°57"}, "page_hash": {"note": "page #57"}, "pages": {"note": "pages 3-57"},
            "ordinal": {"note": "on the 57th page"}, "count": {"note": "page 3 of 64"}, "count_sur": {"note": "page 3/64"},
        }.items():
            with self.subTest(name):
                self.assertNotEqual(reasons(json.dumps(dict(good, **extra))), [])
        for name, extra in {
            "template": {"url_template": "/hfr/<forum>/<slug>-sujet_<post>_<page>.htm"}, "note": {"note": "own message on page 3 of 3"},
            "body": {"request_body": "post=9900101&page=3&p=1&MsgIcon=1&verifrequet=1100&numreponse=9919000002"},
        }.items():
            with self.subTest(name):
                self.assertEqual(reasons(json.dumps(dict(good, **extra))), [])


class PrivateFlagTests(unittest.TestCase):
    """Security finding of #1183: a meta marked private returned before its public topic URLs were read."""

    def refused(self, **fields):
        text = json.dumps(dict({"id": "X1", "account": "user1", "method": "GET", "private": True}, **fields))
        return A.verify_own_message_meta(text, None) and A.Anonymizer(A.Config()).findings(text)

    def test_public_topic_url_refused(self):
        real, private = path("4321", 12), "/forum2.php?config=hfr.inc&cat=prive&post=77&page=1"
        for name, fields in {
            "url": {"url": HOST + real},
            "final_url": {"url": HOST + private, "final_url": HOST + real},
            "query": {"url": HOST + query("4321", 12)},
            "no_category": {"url": HOST + "/forum2.php?post=4321&page=12"},
            "note": {"url": HOST + private, "note": "opened from " + real},
            "redirect": {"url": HOST + private, "redirects": [{"status": 301, "location": real}]},
            "headers": {"url": HOST + private, "response_headers": {"Location": real}},
            "answer_link": {"url": HOST + "/hfr/apple/repondre-4321-12.htm"},
            "alert": {"url": HOST + "/user/modo.php?cat=25&post=4321&page=12"},
            "write": {"url": HOST + "/bddpost.php", "request_body": "cat=25&post=4321&page=12"},
            "encoded": {"url": HOST + "/x?u=" + upper(real)},
            "encoded_twice": {"url": HOST + "/x?u=" + lower(lower(query("4321", 12)))},
            # `cat=prive` somewhere in the text of the meta must not exempt another link, whatever the order.
            "nested_after": {"url": HOST + "/forum1.php?cat=prive&u=" + upper(query("4321", 12))},
            "nested_before": {"url": HOST + query("4321", 12) + "&u=" + upper("/forum1.php?cat=prive")},
            "not_flagged": {"private": False, "url": HOST + private, "final_url": HOST + real},
            # No capture shows a private message at a rewritten path: the directory is no proof (AGENTS §3.1).
            "private_directory": {"url": HOST + "/hfr/prive/a-sujet_4321_12.htm"},
            "logged_out": {"account": "anon", "url": HOST + real},
        }.items():
            with self.subTest(name):
                self.assertTrue(self.refused(**fields))

    def test_private_message_urls_accepted(self):
        for name, fields in {
            "query": {"url": HOST + "/forum2.php?config=hfr.inc&cat=prive&post=77&page=4&p=1"},
            "edit": {"url": HOST + "/message.php?config=hfr.inc&cat=prive&post=77&numreponse=8&page=1"},
            "write": {"url": HOST + "/bdd.php?config=hfr.inc", "request_body": "cat=prive&post=77&page=4"},
            "encoded": {"url": HOST + "/x?u=" + upper("/forum2.php?cat=prive&post=77&page=4")},
            "list": {"url": HOST + "/forum1.php?config=hfr.inc&cat=prive&page=2"},
            "cut_topic": {"url": HOST + path(FAKE, 3)},
        }.items():
            with self.subTest(name):
                self.assertEqual(A.verify_own_message_meta(json.dumps(dict(
                    {"id": "X1", "account": "user1", "private": True}, **fields)), None), [])

    def test_private_directory_does_not_exempt_a_public_meta(self):
        meta = {"id": "X1", "account": "user1", "private": False, "url": HOST + "/hfr/prive/a-sujet_4321_12.htm"}
        self.assertNotEqual(A.verify_own_message_meta(json.dumps(meta), None), [])

    def test_write_that_names_no_topic(self):
        meta = {"id": "X1", "account": "user1", "url": HOST + "/bdd.php?config=hfr.inc", "request_body": "cat=25&page=57&numreponse=7001"}
        self.assertNotEqual(A.verify_own_message_meta(json.dumps(meta), None), [])

    def test_publish_refuses_the_attack(self):
        """The case of the review thread: a capture without a page, its manifest row marked private."""
        for flag in (True, False):
            with self.subTest(private=flag), tempfile.TemporaryDirectory() as folder:
                with open(os.path.join(folder, "X1.meta.json"), "w", encoding="utf-8") as fh:
                    json.dump({"id": "X1", "account": "user1", "url": HOST + path("4321", 12)}, fh)
                entry = {"raw": "X1", "id": "X1", "slug": "x", "ext": None, "private": flag}
                self.assertNotEqual(P.publish_one(A.Anonymizer(A.Config(pseudos=base.PSEUDOS)), folder, folder, entry), [])
                self.assertEqual(os.listdir(folder), ["X1.meta.json"])
                with open(os.path.join(folder, "X1.meta.json"), encoding="utf-8") as fh:
                    self.assertNotIn("private", json.load(fh))  # the raw one: nothing was written over it


class PageTests(unittest.TestCase):
    """Positions the cut fixes and the check did not read."""

    def assert_refused(self, good, edits):
        self.assertEqual(reasons(good), [])
        for name, (old, new) in edits.items():
            with self.subTest(name):
                self.assertIn(old, good)
                self.assertNotEqual(reasons(good.replace(old, new, 1)), [])

    def test_title(self):
        page, form = base.anonymize(base.topic_page()), base.anonymize(base.edit_form())
        self.assertNotIn("Qzwx", page + form)
        self.assert_refused(page, {
            "header": ("<h3>Own topic subject</h3>", "<h3>Velo</h3>"),
            "header_plain": ("<h3>Own topic subject</h3>", "Velo"),
            "header_part": ("<h3>Own topic subject</h3>", "<h3>Own topic subject <b>Velo</b></h3>"),
            "breadcrumb": ('class="Ext">Own topic subject</a></h1>', 'class="Ext">Velo</a></h1>'),
            "breadcrumb_bottom": ('_b_3">&nbsp;<a href="/hfr/apple/own-topic-subject-sujet_9900101_1.htm" class="Ext">Own topic subject',
                                  '_b_3">&nbsp;<a href="/hfr/apple/own-topic-subject-sujet_9900101_1.htm" class="Ext">Velo'),
            "breadcrumb_text": ("Own topic subject</a></h1>", "Own topic subject</a> Velo</h1>"),
            "elsewhere": ("</body>", "<p>Velo</p></body>"),
        })
        self.assert_refused(form, {
            "header": ("Sujet : Own topic subject</th>", "Sujet : Velo</th>"),
            "breadcrumb": ('class="Ext">Own topic subject</a></h1>', 'class="Ext">Velo</a></h1>'),
        })

    def test_title_of_an_own_topic(self):
        """The same positions on a page of a topic the account started (`own_topics`)."""
        head = '<input type="hidden" name="post" value="9900001" />'
        self.assertEqual(A.verify_own_topic(head + "<th>Sujet : <h3>Own topic subject</h3></th>"), [])
        self.assertNotEqual(A.verify_own_topic(head + "<th>&nbsp;Sujet&nbsp;: <h3>Velo</h3></th>"), [])
        self.assertNotEqual(A.verify_own_topic(head + '<h1 id="md_arbo_tree_3">&nbsp;<a class="Ext">Velo</a></h1>'), [])

    def test_topic_page(self):
        good = base.anonymize(base.topic_page())
        cell = '<div><b class="s2">user3</b></div>'
        top = '<div class="s1Ext"></div>'
        self.assert_refused(good, {
            "plus_id": ('id="plus9919000001"', 'id="plus7000001"'),
            "moins_id": ('id="moins9919000002"', 'id="moins7000002"'),
            "short_id": ('id="plus9919000001"', 'id="plus4321"'),
            "id_of_the_other_row": ('id="plus9919000001"', 'id="plus9919000002"'),
            "firstnum_own": ('value="9919000001" name="firstnum"', 'value="9919000002" name="firstnum"'),
            "firstnum_short": ('value="9919000001" name="firstnum"', 'value="4321" name="firstnum"'),
            "firstnum_empty": ('value="9919000001" name="firstnum"', 'value="" name="firstnum"'),
            "numrep": ('name="numrep" value="9919000002"', 'name="numrep" value="9919000001"'),
            "position": ("</body>", '<input type="hidden" name="dep" value="80" /></body>'),
            "unknown_field": ("</body>", '<input type="hidden" name="rank" value="80" /></body>'),
            "author_block": (cell, cell + '<div class="badge"></div>'),
            "author_block_before": (cell, '<span class="badge"></span>' + cell),
            "author_image": (cell, cell + '<img src="/x.gif" alt="" />'),
            "author_text": (cell, cell + "Membre"),
            "author_attribute": ('<b class="s2">user3', '<b class="s2" title="x">user3'),
            "block_after_message": ("Own topic text removed.</div></td>", "Own topic text removed.</div><hr /></td>"),
            "poll": (top, top + '<form action="/user/vote.php?config=hfr.inc"><div class="sondage"></div></form>'),
            "poll_question": (top, top + '<div class="sondage"><b class="s2">Velo ?</b></div>'),
            "poll_result": (top, top + '<div class="sondage"><img src="/x.gif" alt="" /></div>'),
            "poll_topic_field": (top, top + '<input type="hidden" name="numeropost" value="9900101" />'),
            "block_before_messages": ('<table cellspacing="0" class="messagetable">',
                                      '<div class="x"></div><table cellspacing="0" class="messagetable">'),
            "real_id_in_script": ("var listenumreponse", "var last=7000009;var listenumreponse"),
        })

    def test_places_no_rule_read(self):
        """Review of #1205, round 1: head, comments, selects, scripts, attributes, bare numbers and unknown link parts."""
        end, link = "</body>", '<a href="/forum2.php?cat=25&amp;post=9900101%s">Forum</a></body>'
        script = "<script>"
        good = base.anonymize(base.topic_page())
        self.assert_refused(good, dict({
            "keywords": ("<title>", '<meta name="keywords" content="velo, qzwx" /><title>'),
            "og_title": ("<title>", '<meta property="og:title" content="Velo" /><title>'),
            "head_text": ("<title>", "Velo<title>"),
            "canonical": ("<title>", '<link rel="canonical" href="/velo" /><title>'),
            "comment": (end, "<!-- page 57 / 64 --></body>"),
            "style_comment": (end, "<style>/* page 57 */</style></body>"),
            "page_select": (end, '<select name="page"><option value="57">57</option></select></body>'),
            "script_page": (script, "<script>var page = 57;"),
            "script_page_count": (script, "<script>var nbpages=64;"),
            "script_page_compared": (script, "<script>if (cur.page_max == '64') x();"),
            "script_page_json": (script, '<script>var o={"page":57};'),
            "script_page_array": (script, "<script>o['lastPage']=57;"),
            "bare_number": (end, "<p>57</p></body>"),
            "bare_number_4": (end, "<p>4</p></body>"),
            "data_attribute": (end, '<p data-page="57"></p></body>'),
            "unknown_attribute": (end, '<p page="57"></p></body>'),
            "unreadable_tag": (end, '<p class="x"="57"></p></body>'),
            "unquoted_attribute": (end, "<p data-page=57></p></body>"),
            "title_number": (end, '<a href="/" title="Page 57 sur 64">Forum</a></body>'),
            "alt_number": (end, '<img src="/x.gif" alt="57" /></body>'),
            "frame": (end, '<iframe src="https://ads.example/?pg=57"></iframe></body>'),
            "nameless_input": (end, '<input type="text" value="Velo" /></body>'),
            "submit_words": (end, '<input type="submit" name="submit" value="Velo" /></body>'),
            "category_words": (end, '<input type="hidden" name="cat" value="Velo" /></body>'),
            "unknown_path": (end, '<a href="/hfr/apple/velo-qzwx-57.htm">Forum</a></body>'),
        }, **{"link_" + n: (end, link % tail) for n, tail in {
            "p": "&amp;p=57", "start": "&amp;start=480", "array": "&amp;page[]=57", "fragment": "#p57", "encoded": "%26start%3D480"}.items()}))
        for number in "123":  # the pagers' own numbers
            self.assertEqual(reasons(good.replace(end, "<p>%s</p></body>" % number)), [])

    def test_edit_form(self):
        self.assert_refused(base.anonymize(base.edit_form()), {
            "other_message": ('name="numreponse" value="9919000002"', 'name="numreponse" value="9919000001"'),
            "parent_message": ('name="numreponse" value="9919000002"', 'name="numreponse" value="9919000000"'),
            "no_message": ('name="numreponse" value="9919000002"', 'name="numreponse" value=""'),
            "short_message": ('name="numreponse" value="9919000002"', 'name="numreponse" value="4321"'),
            "field_twice": ("</form>", '<input type="hidden" name="numreponse" value="9919000002" /></form>'),
        })

    def test_cut_stops_at_a_poll_or_an_unknown_block(self):
        raw = base.topic_page()
        first, bottom = '<table cellspacing="0" class="messagetable">', '<table><tr class="cBackHeader fondForum2PagesBas">'
        for name, (reason, page) in {
            "vote_form": ("poll", raw.replace('<div class="s1Ext">', '<form action="/user/vote.php?config=hfr.inc"></form><div class="s1Ext">')),
            "poll_result": ("poll", raw.replace('<div class="s1Ext">', '<div class="sondage">Velo ?</div><div class="s1Ext">')),
            "before_messages": ("unknown block", raw.replace(first, "<div>Velo</div>" + first, 1)),
            "after_messages": ("unknown block", raw.replace(bottom, "<div>Velo</div>" + bottom)),
        }.items():
            with self.subTest(name), self.assertRaisesRegex(A.AnonymizeError, reason):
                base.anonymize(page)

    def test_first_page_or_hidden_number_in_a_link(self):
        """A link that names the topic by a parameter has page 3, not 1; a long number is read once decoded, wherever it is."""
        self.assert_refused(base.anonymize(base.topic_page()), {
            "page_1": ("numreponse=9919000002&amp;page=3", "numreponse=9919000002&amp;page=1"),
            "encoded_digits": ("</body>", '<a href="/x?u=%s"></a></body>' % "".join("%%%02X" % ord(c) for c in "7000009")),
        })

    def test_unknown_page_is_a_finding(self):
        """A shape the check does not know gives a finding that names the file, never a crash."""
        good = base.anonymize(base.topic_page())
        for name, page in {
            "no_bottom_pager": good.replace("fondForum2PagesBas", "x"),
            "no_top_pager": good.replace("fondForum2PagesHaut", "x"),
            "bottom_pager_first": good.replace("fondForum2PagesHaut", "fondForum2PagesBas"),
            "no_page_field": good.replace('name="page"', 'name="x"'),
            "cut_short": good[:good.index("fondForum2PagesBas")],
            "messages_only": good[good.index('<table cellspacing="0" class="messagetable">'):good.index('<table><tr class="cBackHeader fondForum2PagesBas')],
            "link_only": '<a href="%s">x</a>' % path(FAKE, 3),
        }.items():
            with self.subTest(name), tempfile.TemporaryDirectory() as folder:
                file = os.path.join(folder, "X1.html")
                with open(file, "w", encoding="utf-8") as fh:
                    fh.write(page)
                code, out = self.run_check(file)
                self.assertEqual(code, 1)
                self.assertIn(file, out)
                self.assertIn("own-message check", out)

    @staticmethod
    def run_check(*argv):
        import contextlib
        import io
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            code = A.main(["check", *argv])
        return code, out.getvalue()


class LimitTests(unittest.TestCase):
    def test_every_topic_of_the_list_passes(self):
        ranks = 99
        topics = [500000 + i for i in range(ranks)]
        config = A.Config(pseudos=base.PSEUDOS, own_message_topics=topics)
        for rank in (0, 3, 9, 10, ranks - 1):
            for raw in (base.topic_page(), base.edit_form()):
                with self.subTest(rank=rank, form="bdd.php" in raw):
                    anon = A.Anonymizer(config)
                    out = anon.anonymize(raw.replace(TOPIC, str(topics[rank])).replace(
                        A.encode_payload(TOPIC), A.encode_payload(str(topics[rank]))))
                    self.assertIn(str(9900101 + rank), out)
                    self.assertEqual(anon.findings(out, account="user1"), [])

    def test_topic_ranges_do_not_meet(self):
        for key in ("own_topics", "own_message_topics"):
            A.Config(**{key: list(range(1, 100))})
            with self.subTest(key), self.assertRaises(ValueError):
                A.Config(**{key: list(range(1, 101))})

    def test_other_members_never_get_an_operator_alias(self):
        for pseudos in ([base.OWN], base.PSEUDOS):
            with self.subTest(len(pseudos)):
                anon = A.Anonymizer(A.Config(pseudos=pseudos))
                out = anon.anonymize(base.topic_page(authors=("Alice Qa", "Bob Qb", "Carol Qc")))
                for alias in ("user3", "user4", "user5"):
                    self.assertIn('<b class="s2">%s</b>' % alias, out)
                self.assertEqual([r for r in anon.findings(out) if "own-" in r[2]], [])

    def test_one_pseudo_is_enough_for_the_cut(self):
        anon = A.Anonymizer(A.Config(pseudos=[base.OWN], own_message_topics=[int(TOPIC)]))
        self.assertEqual(anon.findings(anon.anonymize(base.topic_page())), [])

    def test_a_configuration_without_an_account_is_refused(self):
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "local.json")
            for data in ({}, {"pseudos": []}):
                with open(path, "w", encoding="utf-8") as fh:
                    json.dump(data, fh)
                with self.subTest(data), self.assertRaises(ValueError):
                    A.Config.load(path)

    def test_a_third_operator_is_refused(self):
        """The check knows the accounts by their aliases `user1` and `user2`: a third one would pass for another member."""
        with self.assertRaises(ValueError):
            A.Config(pseudos=["a", "b", "c"])


class ListTests(unittest.TestCase):
    """A list page that links an own-message topic: every row aliased, as for a flagged list, so none stands out."""

    def setUp(self):
        plain = list_row(owntopic="0").split('<td class="sujetCase5">')
        self.row = plain[0] + '<td class="sujetCase5">&nbsp;</td><td class="sujetCase6">' + plain[1].split('<td class="sujetCase6">')[1]
        self.own = self.row.replace("4242", TOPIC)
        self.anon = A.Anonymizer(base.CONFIG)

    def test_rows_are_aliased(self):
        out = self.anon.anonymize(list_page(self.row, self.own, self.row))
        for real in (TOPIC, "4242", "5555555", "777", "8888", "999999", "Qzwx", "12:34"):
            self.assertNotIn(real, out)
        self.assertIn("post=%d&" % (A.FOLLOWED_TOPIC_FIRST + 1), out)
        self.assertEqual(self.anon.findings(out, account="user1"), [])
        self.assertEqual(out, self.anon.anonymize(list_page(self.own, self.row, self.row)))  # its place is not told

    def test_flagged_list(self):
        flagged = list_page(self.row, list_row(), self.own)
        self.assertEqual(self.anon.anonymize(flagged), A.Anonymizer(A.Config(pseudos=base.PSEUDOS)).anonymize(flagged))

    def test_search_results(self):
        """A search hit prints the matching message in the title cell: it goes too, on every row."""
        hit = '</a><br /><a href="/forum2.php?post=%s&amp;numreponse=5555555"><div><b>Hit :</b><span>Alpha Qzwx [...]</span></div></a></td>'
        rows = [r.replace("Secret Title Qzwx</a></td>", "Secret Title Qzwx" + hit % t) for r, t in ((self.row, "4242"), (self.own, TOPIC))]
        out = self.anon.anonymize(list_page(*rows))
        self.assertNotIn("Qzwx", out)
        self.assertEqual(self.anon.findings(out, account="user1"), [])

    def test_other_list_unchanged(self):
        self.assertIn("post=4242&", self.anon.anonymize(list_page(self.row, self.row)))

    def test_check_refuses_a_row_put_back(self):
        out = self.anon.anonymize(list_page(self.row, self.own))
        last = out.rindex("<tr class=\"sujet")
        real = out[:last] + self.row + out[out.index("</tr>", last) + 5:]
        self.assertNotEqual(A.verify_followed_lists(real), [])

    def test_topic_named_outside_the_rows_stops(self):
        with self.assertRaises(A.AnonymizeError):
            self.anon.anonymize(list_page(self.own, '<a href="%s">x</a>' % path(TOPIC, 5)))
        with self.assertRaises(A.AnonymizeError):
            self.anon.anonymize(list_page(self.own), context='{"note": "for %s"}' % path(TOPIC, 5))


class SafetyNetTests(unittest.TestCase):
    """Two parts of the check that no test held: removing either one left the suite green."""

    def test_publish_checks_the_meta_against_its_page(self):
        """`publish_one` gives the meta check the page it is about to write: `findings` alone cannot see it."""
        page = ('<input name="post" value="4321" /><td class="messCase1"><b class="s2">Alice Qa</b></td>'
                '<td class="messCase2"></td>')
        with tempfile.TemporaryDirectory() as raw, tempfile.TemporaryDirectory() as dest:
            with open(os.path.join(raw, "X1.html"), "w", encoding="utf-8") as fh:
                fh.write(base.topic_page())
            entry = {"raw": "X1", "id": "X1", "slug": "x", "ext": "html", "private": False}
            for url, ok in ((path(TOPIC, 5), True), ("/forum1.php?config=hfr.inc&cat=25", False), (path("4321", 12), False)):
                with open(os.path.join(raw, "X1.meta.json"), "w", encoding="utf-8") as fh:
                    json.dump({"id": "X1", "account": "user1", "url": HOST + url}, fh)
                leaks = P.publish_one(A.Anonymizer(base.CONFIG), raw, dest, entry)
                with self.subTest(url):
                    self.assertEqual(leaks == [], ok, leaks)
                    self.assertEqual(sorted(os.listdir(dest)), ["X1-x.html", "X1.meta.json"] if ok else [])
                for name in os.listdir(dest):
                    os.remove(os.path.join(dest, name))
        self.assertEqual(A.verify_own_message_meta(json.dumps({"url": HOST + path("4321", 12)}), page), [])

    def test_operator_next_to_an_own_topic_alias(self):
        """`verify_operator_members` takes both alias ranges, 99000NN and 99001NN, for what they are, and no other id."""
        for topic, ok in (("9900001", True), ("9900101", True), ("9900199", True), ("9900201", False), ("99001011", False), ("4321", False)):
            text = list_page(list_row(post=topic).replace("4242", topic).replace(">user3</a>", ">user1</a>"))
            with self.subTest(topic):
                self.assertEqual(A.verify_operator_members(text, "user1") == [], ok)


if __name__ == "__main__":
    unittest.main()
