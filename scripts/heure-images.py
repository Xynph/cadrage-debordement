import sys,glob,io,base64,os,re
from PIL import Image
for f in sorted(glob.glob(sys.argv[1]+"/*.png")+glob.glob(sys.argv[1]+"/*.jpg")):
    n=os.path.basename(f);m=re.search(r"(\d{3})",n)
    if not m or not(int(m[1]) in range(18,25) or int(m[1]) in range(32,58) or int(m[1])>=149 or "club" in n): continue
    b=io.BytesIO();Image.open(f).convert("RGB").resize((1280,720)).save(b,"JPEG",quality=72)
    s=base64.b64encode(b.getvalue()).decode()
    for i in range(0,len(s),4000): print("H3IMG",n,i//4000,s[i:i+4000])
