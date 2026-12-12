import web_html_escape as H
import time
set s to bytes.text([38, 67, 111, 117, 110, 116, 101, 114, 67, 108, 111, 99, 107, 119, 105, 115, 101, 67, 111, 110, 116, 111, 117, 114, 73, 110, 116, 101, 103, 114, 97, 108])
set parts to []
repeat 50000 times
    append("parts", s)
end
set s to text.join(parts, "")
set started to time.now()
set r to H.unescape_html(s)
set finished to time.now()
set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
print("in=" + to_text(length(s)) + " out=" + to_text(length(r)) + " secs=" + to_text(elapsed) + "\n")
