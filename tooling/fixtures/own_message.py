"""Pages of a public topic that hold an operator account's message (`own_message_topics` in local.json).

The page number is anonymized too (#1174): the page is cut down to a fixed shape, the same whatever the real one:
page 3 of 3, two messages (another member's, then the operator's), one row of related topics; on the edit form, one
reviewed reply by another member. What the cut does not know stops the anonymizer. `anonymize.py` verifies the result
with its own patterns (`verify_own_message`).

A link of the topic may be written inside another one (`?u=%2Fforum2.php%3Fpost%3D…%26page%3D5`, encoded any number of
times): it is rewritten when it can be written back the same way, else it stops the anonymizer (#1205).
"""
import html
import re
import urllib.parse

PAGE = 3
MESSAGE_BASE = 9919000000   # + 10 * topic rank: 0 the `parents` value, 1 the other message, 2 the own one
SLUG = "own-topic-subject"
ROW_CLASSES = ("cBackCouleurTab2", "cBackCouleurTab1")
_TABLE_RE = re.compile(r"<table\b[^>]*\bclass=\"messagetable\"[^>]*>")
_AUTHOR_RE = re.compile(r"<b class=\"s2\">(.*?)</b></div>", re.S)
_NUMBER_RE = re.compile(r"<a name=\"t(\d+)\"></a>")
_PAGER_RE = re.compile(
    r"<div class=\"left\"><b>&nbsp;Page&nbsp;: </b>(?P<links>(?:(?!</div>).)*)</div>"
    r"<div class=\"pagepresuiv\">(?:(?!</div>).)*Page Suivante(?:(?!</div>).)*</div>"
    r"<div class=\"pagepresuiv\">(?:(?!</div>).)*Page Précédente(?:(?!</div>).)*</div>", re.S)
_RELATED_RE = re.compile(r"(<table\b[^>]*\bid=\"sujetrelatif\"[^>]*>)(.*?)(</table>)", re.S)
_RELATED_ROW_RE = re.compile(r"<tr class=\"cBackTab1 s2\">(?:(?!</tr>).)*</tr>", re.S)
_QUICK_RE = re.compile(r"<table\b[^>]*>\s*<tr class=\"message\"[^>]*>\s*<td class=\"messCase1bis\"[^>]*>([^<]*)</td>")
_FIRST_REVIEW_RE = re.compile(r"(<tr class=\"reponse\">\s*<td class=\"messCase1bis\"[^>]*>)([^<]*)(</td>)")


_RUN_RE = re.compile(r"[^\s\"'<>]+")
_DOUBLE_RE, _SINGLE_RE = re.compile(r"\"[^\"<>]*\""), re.compile(r"'[^'<>]*'")
# Every escape of a JavaScript string, `%uXXXX` of its `escape()` too: a backslash before any other character is dropped.
_JS_ESCAPE_RE = re.compile(r"\\u\{([0-9A-Fa-f]+)\}|(?:\\|%)u([0-9A-Fa-f]{4})|\\x([0-9A-Fa-f]{2})|\\([0-3][0-7]{2}|[0-7]{1,2})|\\(.)", re.S)


def _js_char(m):
    number = m.group(1) or m.group(2) or m.group(3)
    if m.group(5):
        return " " if m.group(5) in "bfnrtv\n" else m.group(5)
    code = int(number, 16) if number else int(m.group(4), 8)
    return chr(code) if code < 0x110000 else "\ufffd"


def _encoder(quote, safe, low):
    def encode(s):
        out = quote(s, safe=safe)
        return re.sub(r"%[0-9A-F]{2}", lambda m: m.group(0).lower(), out) if low else out
    return encode


# How a link may be written back: one of these gives the original text again, or the cut stops.
_ENCODINGS = [(unquote, _encoder(quote, safe, low))
              for unquote, quote in ((urllib.parse.unquote, urllib.parse.quote), (urllib.parse.unquote_plus, urllib.parse.quote_plus))
              for safe in ("", "/", "/:") for low in (False, True)]


def decoded(s):
    """`s` with entities, `%`-escapes and JavaScript escapes read until none is left. Each pass shortens the text."""
    while True:
        out = urllib.parse.unquote(_JS_ESCAPE_RE.sub(_js_char, html.unescape(s)))
        if out == s:
            return s
        s = out


class OwnMessageError(ValueError):
    """The page has a shape the cut does not know."""


def _once(pattern, repl, text, what, count=1):
    out, n = re.subn(pattern, repl, text, flags=re.S)
    if n != count:
        raise OwnMessageError("own message page: %s found %d times, %d expected; extend own_message.py" % (what, n, count))
    return out


def _table_end(text, start):
    """End of the table opened at `start` (nested tables counted)."""
    depth = 0
    for m in re.compile(r"<(/?)table\b[^>]*>", re.I).finditer(text, start):
        depth += -1 if m.group(1) else 1
        if depth == 0:
            return m.end()
    raise OwnMessageError("own message page: table without an end")


class Cut:
    """The cut of the pages of one topic: real ids and page in, fixed values out."""

    def __init__(self, topic, fake_topic, rank, is_own):
        self.topic, self.fake_topic, self.is_own = topic, fake_topic, is_own
        self.base = MESSAGE_BASE + 10 * rank
        self.index = {}  # real message id -> 0 (the other member's) or 1 (the own one)

    def message(self, real):
        """Alias of a message id; one of a removed message stops the run."""
        if real in self.index:
            return str(self.base + 1 + self.index[real])
        if real in {str(self.base + 1 + i) for i in self.index.values()}:
            return real  # already an alias
        raise OwnMessageError("own message page: a link names a message that is not kept")

    def _index(self, real):
        return int(self.message(real)) - self.base - 1

    def urls(self, s, whole=False):
        """Every link of the topic in `s`, with the fixed page, index and ids, whatever its encoding.

        whole: `s` is one text (a member of a meta, a decoded link), not a page: a blank does not end its link."""
        s = self._plain(_RUN_RE.sub(lambda m: self._encoded(m.group(0)), s))
        if whole:
            s = self._link(s)
        links = [m.group(0) for rx in (_RUN_RE, _DOUBLE_RE, _SINGLE_RE) for m in rx.finditer(s)]
        for link in links + [s] * whole:
            # Read as a browser would, nothing real may be left: rewriting the decoded link must change nothing.
            read = decoded(link)
            if read != link and self._link(read) != read:
                raise OwnMessageError("own message page: a link of the topic in an unknown encoding; extend own_message.py")
        return s

    def _encoded(self, run):
        """A run of text without blanks or quotes, with the links written inside its `%`-encoded values rewritten."""
        if "%" not in run:
            return run
        parts = re.split(r"([?&;=#])", run)
        for i, part in enumerate(parts):
            inner = urllib.parse.unquote(part)
            if inner == part or self._encoded_link(inner) == inner:
                continue
            decode, encode = next(((d, e) for d, e in _ENCODINGS if e(d(part)) == part), (None, None))
            if encode is None:
                raise OwnMessageError("own message page: a link of the topic in an unknown encoding; extend own_message.py")
            parts[i] = encode(self._encoded_link(decode(part)))
        return "".join(parts)

    def _encoded_link(self, s):
        return self._link(self._encoded(s))

    def _plain(self, s):
        """The links of the topic that `s` writes without encoding (`&amp;` aside)."""
        # HFR writes raw spaces in a query: a quoted value is one link, then every run without blanks is.
        for quoted in (_DOUBLE_RE, _SINGLE_RE):
            s = quoted.sub(lambda m: self._query(m.group(0)), s)
        s = _RUN_RE.sub(lambda m: self._query(m.group(0)), s)
        return self._ids(s, pagers=True)

    def _link(self, s):
        """The same for a text that is one link, decoded: blanks and quotes do not end it."""
        return self._ids(self._query(s))

    def _ids(self, s, pagers=False):
        """The ids, slugs and pages of the rewritten links. pagers: keep page 2 of the alias, which only they name."""
        t = r"(?:%s|%s)" % (self.topic, self.fake_topic)

        def slugged(m):
            page = m.group(1)
            if page is None:
                return "%s-sujet_%s" % (SLUG, self.fake_topic)
            pager = pagers and m.group(0).endswith("sujet_%s_2" % self.fake_topic)
            return "%s-sujet_%s_%d" % (SLUG, self.fake_topic, 2 if pager else 1 if int(page) == 1 else PAGE)
        s = re.sub(r"(?<![^/\"'<>\s?#=&;])[^/\"'<>\s?#=&;%%]*?sujet_%s(?!\d)(?:_(\d+))?" % t, slugged, s)
        s = re.sub(r"\bciter-%s-(\d+)-\d+-\d+" % t, lambda m: "citer-%s-%s-%d-%d" % (
            self.fake_topic, self.message(m.group(1)), PAGE, self._index(m.group(1))), s)
        s = re.sub(r"\bediter-%s-(\d+)-\d+" % t,
                   lambda m: "editer-%s-%s-%d" % (self.fake_topic, self.message(m.group(1)), PAGE), s)
        s = re.sub(r"\brepondre-%s-\d+" % t, "repondre-%s-%d" % (self.fake_topic, PAGE), s)
        for real in sorted(self.index, key=len, reverse=True):
            s = re.sub(r"(?<!\d)%s(?!\d)" % real, self.message(real), s)
        return re.sub(r"(?<!\d)%s(?!\d)" % self.topic, self.fake_topic, s)

    def _query(self, q):
        """A link with the parameters that place a message in the topic fixed, when it names the topic."""
        if not re.search(r"(?:(?<!\w)(?:post|topic_id|numeropost)=|sujet_|\btopics/)(?:%s|%s)(?!\d)" % (self.topic, self.fake_topic), q):
            return q
        named = [self._index(n) for n in re.findall(r"(?<!\w)(?:numreponse|numrep|post_id|firstnum|currentnum)=0*([1-9]\d*)", q)]
        q = re.sub(r"(?<!\w)parents=\d*", "parents=%d" % self.base, q)
        q = re.sub(r"(?<!\w)page=\d+", "page=%d" % PAGE, q)
        q = re.sub(r"(?<!\w)dep=\d+", "dep=0", q)
        return re.sub(r"(?<!\w)ref=\d+", "ref=%d" % (named[0] if named else 0), q)

    def page(self, text):
        """The page cut to the fixed shape: a topic page or the edit form of the own message."""
        if _TABLE_RE.search(text):
            text = self._topic(text)
        elif re.search(r"<form name=\"hop\"[^>]*\baction=\"/bdd\.php\?", text):
            text = self._form(text)
        else:
            raise OwnMessageError("own message page: neither a topic page nor an edit form; extend own_message.py")
        return self.urls(text)

    def _page_field(self, text):
        number = re.search(r"<input type=\"hidden\" name=\"page\" value=\"(\d+)\" />", text)
        if not number or int(number.group(1)) < 2:
            raise OwnMessageError("own message page: no page number, or page 1 (not supported)")
        return _once(r"(<input type=\"hidden\" name=\"page\" value=\")\d+(\" />)", r"\g<1>%d\2" % PAGE, text, "page field")

    def _topic(self, text):
        text = self._page_field(text)
        starts = [m.start() for m in _TABLE_RE.finditer(text)]
        end = _table_end(text, starts[-1])
        kept = {}
        for start, stop in zip(starts, starts[1:] + [end]):
            message = text[start:stop]
            author, number = _AUTHOR_RE.search(message), _NUMBER_RE.search(message)
            if not author or not number:
                continue  # an advertisement
            if self.is_own(author.group(1)):
                kept[1] = (number.group(1), message)      # the last own message
            else:
                kept.setdefault(0, (number.group(1), message))
        if set(kept) != {0, 1}:
            raise OwnMessageError("own message page: needs an own message and one by another member")
        self.index = {kept[i][0]: i for i in kept}
        text = text[:starts[0]] + "".join(self._message(kept[i][1], i) for i in (0, 1)) + text[end:]
        text = _once(r"var listenumreponse=new Array\([^)]*\)",
                     'var listenumreponse=new Array("%s","%s")' % (kept[0][0], kept[1][0]), text, "message list")
        text = _once(r"(<input type=\"hidden\" name=\"numrep\" value=\")\d*(\" />)", r"\g<1>%s\2" % kept[1][0], text, "numrep")
        text = _once(r"(<input type=\"hidden\" value=\")\d*(\" name=\"firstnum\" />)", r"\g<1>%s\2" % kept[0][0], text, "firstnum")
        text = _once(r"<title>(?:(?!</title>).)*? - Page : \d+(?= - )", "<title>Title - Page : %d" % PAGE, text, "title")
        self._alone(text)
        text = self._pagers(text)
        return self._related(text)

    @staticmethod
    def _alone(text):
        """Stop at a poll or any other block above, between or below the messages: the fixed shape has none."""
        if re.search(r"/user/vote\.php|class=\"[^\"]*\bsondage\b|close_sondage", text):
            raise OwnMessageError("own message page: a poll; extend own_message.py")
        first, last = _TABLE_RE.search(text), list(_TABLE_RE.finditer(text))[-1]
        if not re.search(r"<tr class=\"cBackHeader fondForum2PagesHaut\">(?:(?!</tr>).)*</tr>\s*"
                         r"<tr class=\"cBackHeader fondForum2Title\">(?:(?!</tr>).)*</tr>\s*</table>\s*\Z",
                         text[:first.start()], re.S) or not re.match(
                             r"\s*<table\b[^>]*>\s*<tr class=\"cBackHeader fondForum2PagesBas\">", text[_table_end(text, last.start()):]):
            raise OwnMessageError("own message page: an unknown block next to the messages; extend own_message.py")

    @staticmethod
    def _message(message, index):
        """One message with nothing optional: no mood, avatar, transactions link or configuration link."""
        end = _table_end(message, 0)
        message = message[:end]
        author = _AUTHOR_RE.search(message)
        body = message.index('<td class="messCase2"', author.end())
        message = message[:author.end()] + "</td>" + message[body:]
        message = re.sub(r"<a href=\"/configuration\.php\?[^>]*>(?:(?!</a>).)*</a>", "", message, flags=re.S)
        if "/icones/message/icon1.gif" not in message[:author.start()]:
            raise OwnMessageError("own message page: a message with its own icon; extend own_message.py")
        message = message.replace('<a name="bas"></a>', "")
        if index == 1:
            message = _NUMBER_RE.sub(lambda m: m.group(0) + '<a name="bas"></a>', message, count=1)
        return _once(r"(<tr class=\"message )cBackCouleurTab\d", r"\1" + ROW_CLASSES[index], message, "message row")

    def _pagers(self, text):
        def pager(m):
            base = re.search(r"<a href=\"([^\"]*?)[^/\"]*sujet_%s_1\.htm\" class=\"cHeader\">1</a>" % self.topic, m.group("links"))
            if not base:
                raise OwnMessageError("own message page: pager without a plain link to page 1; extend own_message.py")
            link = '<a href="%s%s-sujet_%s_%%d.htm" class="cHeader"%%s>%%s</a>' % (base.group(1), SLUG, self.fake_topic)
            pages = "".join("&nbsp;&nbsp;" + link % (n, "", n) for n in range(1, PAGE))
            return ('<div class="left"><b>&nbsp;Page&nbsp;: </b>%s&nbsp;&nbsp;<b>%d</b></div><div class="pagepresuiv">'
                    '<span class="cFondu">Page Suivante</span></div><div class="pagepresuiv">%s</div>'
                    % (pages, PAGE, link % (PAGE - 1, ' accesskey="w"', "Page Précédente")))
        text, n = _PAGER_RE.subn(pager, text)
        if n != 2:
            raise OwnMessageError("own message page: %d pagers, 2 expected; extend own_message.py" % n)
        return text

    @staticmethod
    def _related(text):
        def cut(m):
            head = re.match(r"\s*<tr class=\"cBackHeader\">.*?</tr>", m.group(2), re.S)
            row = _RELATED_ROW_RE.search(m.group(2))
            if not head or not row or row.group(0).count("<td>") != 2:
                raise OwnMessageError("own message page: related topics of an unknown shape; extend own_message.py")
            return m.group(1) + head.group(0) + row.group(0) + m.group(3)
        text, n = _RELATED_RE.subn(cut, text)
        if n != 1:
            raise OwnMessageError("own message page: no related topics; extend own_message.py")
        return text

    @staticmethod
    def _options(text):
        """The account's option boxes and personal smileys, the same for every form."""
        for name in ("signature", "smiley", "emaill"):
            def box(m, on=name == "signature"):
                tag = m.group(0).replace(' checked="checked"', "")
                return re.sub(r"( name=\"\w+\")", r'\1 checked="checked"', tag) if on else tag
            text = _once(r"<input\b[^>]*\btype=\"checkbox\"[^>]*\bname=\"%s\"[^>]*>" % name, box, text, name + " box")
        smileys = "".join('<img src="https://forum-images.hardware.fr/images/perso/%suser1.gif" alt="[:%s]" title="[:%s]" '
                          'onclick="putSmiley(this.alt,this.src)" />' % (folder, code, code)
                          for folder, code in (("", "user1"), ("1/", "user1:1")))
        return _once(r"(<div id=\"dynamic_smilies\">)(?:\s*<img\b[^>]*/images/perso/[^>]*>)*", r"\g<1>" + smileys, text,
                     "personal smileys")

    def _form(self, text):
        text = self._page_field(text)
        number = re.search(r"<input type=\"hidden\" name=\"numreponse\" value=\"(\d+)\" />", text)
        if not number:
            raise OwnMessageError("own message page: edit form without numreponse")
        self.index = {number.group(1): 1}
        text = _once(r"(<input type=\"hidden\" name=\"parents\" value=\")\d*(\" />)", r"\g<1>%d\2" % self.base, text, "parents")
        text = self._options(text)
        if not re.search(r"value=\"1\" name=\"MsgIcon\" checked=\"checked\"", text):
            raise OwnMessageError("own message page: a message with its own icon; extend own_message.py")
        text = _once(r"(<textarea\b[^>]*\bname=\"content_form\"[^>]*>)(?:(?!</textarea>).)*", r"\1Text", text, "text area")
        rows = list(_QUICK_RE.finditer(text))
        other = next((r for r in rows if not self.is_own(r.group(1))), None)
        if not other:
            raise OwnMessageError("own message page: no reviewed reply by another member")
        row = text[other.start():_table_end(text, other.start())]
        row = _once(r"background-color:#\w+", "background-color:#BBBBBB", row[:row.index("<td")], "row color") + row[row.index("<td"):]
        end = _table_end(text, rows[-1].start())
        if "messCase1bis" in text[end:]:
            raise OwnMessageError("own message page: reviewed replies of an unknown shape; extend own_message.py")
        text = text[:rows[0].start()] + row + text[end:]
        text, n = _FIRST_REVIEW_RE.subn(lambda m: m.group(1) + other.group(1) + m.group(3), text)
        if n != 1:
            raise OwnMessageError("own message page: no last reply; extend own_message.py")
        return text
