"""Convert the RGB565 stream dumped by tb_tft to a display preview."""
import numpy as np
from PIL import Image

rgb = np.loadtxt('.cache/tft.hex',dtype='i',converters=lambda s:int(s,16)).reshape(272,480)
rgb = np.rot90(rgb)
channels = [(rgb>>shift & mask)*255//mask for shift,mask in [(11,31),(5,63),(0,31)]]
Image.fromarray(np.stack(channels,axis=-1).astype('uint8')).save('doc/tft.png')
