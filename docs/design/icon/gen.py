def cap(shadow, board, base, outline, knob, tassel_line, sw=26):
    B="M328 553v143q184 113 369 0V553"
    P="512,256 881,445 512,635 143,445"
    o=26
    return f'''<g stroke="{outline}" stroke-width="{sw}" stroke-linejoin="round" stroke-linecap="round">
<g transform="translate({o} {o})" fill="{shadow}" stroke="{shadow}"><path d="{B}"/><polygon points="{P}"/></g>
<path d="{B}" fill="{base}"/><polygon points="{P}" fill="{board}"/>
<path d="M809 486v195" fill="none" stroke="{tassel_line}"/><circle cx="809" cy="722" r="41" fill="{knob}"/></g>'''
def svg(inner,bg=None):
    r=f'<rect width="1024" height="1024" fill="{bg}"/>' if bg else ''
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">{r}{inner}</svg>'
W=dict(shadow="#1A1530",board="#FFD23F",base="#FF7A2F",outline="#1A1530",knob="#27C28A",tassel_line="#1A1530")
open("icon-layer-bg.svg","w").write(svg("",bg="#7B4DFF"))
open("icon-layer-symbol.svg","w").write(svg(cap(**W)))
open("AppIcon-Light.svg","w").write(svg(cap(**W),bg="#7B4DFF"))
D=dict(W,shadow="#7B4DFF")
open("AppIcon-Dark.svg","w").write(svg(cap(**D),bg="#1A1530"))
T=dict(shadow="#555",board="#FFFFFF",base="#BBBBBB",outline="#000000",knob="#FFFFFF",tassel_line="#000000")
open("AppIcon-Tinted.svg","w").write(svg(cap(**T),bg="#000000"))
