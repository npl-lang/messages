(define-library (testkit xmpp-client)
  ;; 脚本化 XMPP 客户端（T-TEST-001）：真实 TCP 字节流，
  ;; 连接/流头/PLAIN 认证/bind/发收 stanza/断言/关闭。
  (export make-xmpp-client xmpp-connect! xmpp-header! xmpp-auth! xmpp-bind!
          xmpp-send! xmpp-recv! xmpp-close! xmpp-state xmpp-full-jid
          xmpp-socket xmpp-buffer)
  (import (scheme base)
          (npl binary)
          (npl net)
          (npl string))
  (begin
    (define-record-type <xmpp-client>
      (%make-xmpp-client host port sock state full-jid buf) xmpp-client?
      (host xmpp-host)
      (port xmpp-port)
      (sock xmpp-socket xmpp-socket-set!)
      (state xmpp-state xmpp-state-set!)
      (full-jid xmpp-full-jid xmpp-full-jid-set!)
      (buf xmpp-buffer xmpp-buffer-set!))

    (define (substr-index hay needle)
      (let ((n (string-length needle))
            (len (string-length hay)))
        (let loop ((i 0))
          (cond ((> i (- len n)) #f)
                ((string=? (substring hay i (+ i n)) needle) i)
                (else (loop (+ i 1)))))))

    (define (make-xmpp-client host port)
      (%make-xmpp-client host port #f 'new #f ""))

    (define (xmpp-connect! c)
      (let ((sock (tcp-connect (xmpp-host c) (xmpp-port c))))
        (socket-timeout-set! sock 3000)
        (xmpp-socket-set! c sock))
      (xmpp-state-set! c 'connected)
      c)

    (define (read-more! c)
      (let ((s (xmpp-socket c)))
        (let ((bv (socket-read s 4096)))
          (if (eof-object? bv)
              (eof-object)
              (begin
                (xmpp-buffer-set! c (string-append (xmpp-buffer c) (utf8->string bv)))
                (xmpp-buffer c))))))

    (define (recv-until! c marker)
      (let loop ()
        (let ((buf (xmpp-buffer c)))
          (if (string-contains buf marker)
              (let ((pos (+ (substr-index buf marker) (string-length marker))))
                (xmpp-buffer-set! c (substring buf pos (string-length buf)))
                (substring buf 0 pos))
              (if (eof-object? (read-more! c))
                  #f
                  (loop))))))

    (define (xmpp-recv! c . maybe-marker)
      (let ((m (if (null? maybe-marker) "</message>" (car maybe-marker))))
        (recv-until! c m)))

    (define (xmpp-header! c domain)
      (let ((hdr (string-append
                   "<?xml version='1.0'?><stream:stream to='" domain
                   "' version='1.0' xmlns='jabber:client' "
                   "xmlns:stream='http://etherx.jabber.org/streams'>")))
        (socket-write-all (xmpp-socket c) (string->utf8 hdr))
        (recv-until! c "<stream:features>")))

    (define (xmpp-auth! c user pass)
      (let* ((nul (string (integer->char 0)))
             (raw (string-append nul user nul pass))
             (cred (base64-encode (string->utf8 raw)))
             (auth (string-append
                     "<auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='PLAIN'>"
                     cred "</auth>")))
        (socket-write-all (xmpp-socket c) (string->utf8 auth))
        (let ((r (recv-until! c "<success")))
          (when r (xmpp-state-set! c 'authenticated))
          r)))

    (define (xmpp-bind! c domain)
      (xmpp-header! c domain)
      (socket-write-all (xmpp-socket c)
        (string->utf8 "<iq type='set' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></iq>"))
      (let ((r (recv-until! c "</iq>")))
        (when r
          (let* ((start (substr-index r "<jid>"))
                 (end (substr-index r "</jid>")))
            (when (and start end)
              (xmpp-full-jid-set! c
                (substring r (+ start 5) end))
              (xmpp-state-set! c 'bound))))
        r))

    (define (xmpp-send! c stanza)
      (socket-write-all (xmpp-socket c) (string->utf8 stanza)))

    (define (xmpp-close! c)
      (when (xmpp-socket c)
        (guard (e (else #f))
          (socket-write-all (xmpp-socket c)
            (string->utf8 "</stream:stream>")))
        (guard (e (else #f)) (socket-close (xmpp-socket c))))
      (xmpp-socket-set! c #f)
      (xmpp-state-set! c 'closed))))
