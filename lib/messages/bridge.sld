(define-library (messages bridge)
  ;; XMPP <-> ActivityPub 桥接规则的单一事实来源。
  ;; 具体翻译在 P3 实现；此处先固化语义，避免 federation 与 microblog 互相 import。
  (export bridge-rules bridge-translate)
  (import (scheme base))
  (begin
    ;; 每条规则：(本地语义 . 远端语义 / 处理策略)
    (define bridge-rules
      '((follow-remote-same-software . roster-subscription-both)
        (follow-remote-pure-ap       . microblog-contact-only)
        (follow-remote-pure-xmpp     . roster-only)
        (post-public                 . create-note-as-public)
        (post-followers-only         . create-note-to-followers)
        (reply                       . create-note-in-reply-to)
        (like                        . like)
        (announce                    . announce)
        (retract                     . delete-tombstone)
        (edit                        . update-note)
        (media                       . document-attachment)))

    (define (bridge-translate . args)
      (error "bridge-translate: 尚未实现（P3 ActivityPub 桥接）" args))))
