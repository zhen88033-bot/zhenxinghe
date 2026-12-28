# Deterministic original periodic industrial surface channels (grayscale data, not sRGB)
from pathlib import Path
import numpy as np
from PIL import Image
N=1024
rng=np.random.default_rng(20261228)
fy=np.fft.fftfreq(N)[:,None]
fx=np.fft.rfftfreq(N)[None,:]
def field(sx,sy):
    z=rng.normal(0,1,(N,N))
    f=np.fft.rfft2(z)
    filt=np.exp(-2*np.pi**2*((fx*sx)**2+(fy*sy)**2))
    x=np.fft.irfft2(f*filt,s=(N,N),axes=(-2,-1))
    return (x-x.mean())/(x.std()+1e-6)
base=field(1.2,1.2)
mid=field(12,12)
macro=field(86,70)
specks=np.maximum(base-1.45,0)
albedo=np.clip(.53+.055*base+.078*mid+.046*macro-.068*specks,0.1,.92)
rough=np.clip(.54+.047*base+.12*field(6,6)+.09*macro,0.08,.93)
brush=np.clip(.5+.19*field(43,.7)+.068*field(6,1.8)+.035*base,.04,.96)
data=np.round(np.stack([albedo,rough,brush],axis=-1)*255).astype(np.uint8)
out=Path(__file__).resolve().parents[1]/"资源"/"贴图"/"制造业表面数据.png"
Image.fromarray(data,"RGB").save(out,optimize=True)
print(out,out.stat().st_size)
