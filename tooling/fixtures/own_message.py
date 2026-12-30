"""Pages of a public topic that hold an operator account's message (`own_message_topics` in local.json).

The page number is anonymized too (#1174): the page is cut down to a fixed shape, the same whatever the real one:
page 3 of 3, two messages (another member's, then the operator's), one row of related topics; on the edit form, one
reviewed reply by another member. What the cut does not know stops the anonymizer. `anonymize.py` verifies the result
with its own patterns (`verify_own_message`).
"""
import re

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
        if real not in self.index:
            raise OwnMessageError("own message page: a link names a message that is not kept")
        return str(self.base + 1 + self.index[real])

    def urls(self, s):
        """Every link of the topic in `s`, with the fixed page, index and ids."""
        t = self.topic
        s = re.sub(r"/[^/\"'<>\s?#]*?-?sujet_%s_(\d+)" % t,
                   lambda m: "/%s-sujet_%s_%d" % (SLUG, self.fake_topic, 1 if m.group(1) == "1" else PAGE), s)
        s = re.sub(r"\bciter-%s-(\d+)-\d+-\d+" % t, lambda m: "citer-%s-%s-%d-%d" % (
            self.fake_topic, self.message(m.group(1)), PAGE, self.index[m.group(1)]), s)
        s = re.sub(r"\bediter-%s-(\d+)-\d+" % t,
                   lambda m: "editer-%s-%s-%d" % (self.fake_topic, self.message(m.group(1)), PAGE), s)
        s = re.sub(r"\brepondre-%s-\d+" % t, "repondre-%s-%d" % (self.fake_topic, PAGE), s)
        s = re.sub(r"\?[^\"'<>\s]*\bpost=%s(?!\d)[^\"'<>\s]*" % t, self._query, s)
        for real in sorted(self.index, key=len, reverse=True):
            s = re.sub(r"(?<!\d)%s(?!\d)" % real, self.message(real), s)
        return re.sub(r"(?<!\d)%s(?!\d)" % t, self.fake_topic, s)

    def _query(self, m):
        q = m.group(0)
        named = re.search(r"\b(?:numreponse|numrep)=([1-9]\d*)", q)
        index = 0
        if named:
            self.message(named.group(1))
            index = self.index[named.group(1)]
        q = re.sub(r"\bpage=\d+", "page=%d" % PAGE, q)
        return re.sub(r"\bref=\d+", "ref=%d" % index, q)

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
        text = self._pagers(text)
        return self._related(text)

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
