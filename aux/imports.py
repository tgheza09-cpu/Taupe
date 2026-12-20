import sys,struct as st
data=open(sys.argv[1],'rb').read()
o=32; libs=['self']
for x in range(st.unpack_from('<I',data,16)[0]):
 c,s=st.unpack_from('<II',data,o)
 if c in (0xc,0x80000018,0x8000001f):libs.append(data[o+24:o+s].split(b'\0')[0].decode())
 if c==2:sym,n,strings,l=st.unpack_from('<4I',data,o+8)
 o+=s
if len(sys.argv)==2: print(libs)
for i in range(n):
 a,t,b,d,v=st.unpack_from('<IBBHQ',data,sym+i*16)
 if t&14 or d>>8>=len(libs):continue
 name=data[strings+a:data.find(b'\0',strings+a)].decode()
 if len(sys.argv)==2 or name in sys.argv[2:]: print(name,libs[d>>8].split('/')[-1])
