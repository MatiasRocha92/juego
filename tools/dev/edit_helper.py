def rd(p):
    b=open(p,'rb').read().decode('utf-8'); return b.replace('\r\n','\n'), ('\r\n' in b)
def wr(p,s,c):
    open(p,'wb').write((s.replace('\n','\r\n') if c else s).encode('utf-8'))
def ed(p,pairs):
    s,c=rd(p)
    for a,b in pairs:
        assert s.count(a)==1,(p,s.count(a),a[:90])
        s=s.replace(a,b)
    wr(p,s,c)
