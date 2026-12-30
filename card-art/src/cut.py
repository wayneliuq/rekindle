import cv2,numpy as np,onnxruntime as o,sys,time
D='/mnt/project-files/mobile-game/card-art/ai/'; so=o.SessionOptions(); so.intra_op_num_threads=4; so.enable_cpu_mem_arena=False
S=o.InferenceSession('/tmp/bire.onnx',so,providers=['CPUExecutionProvider'])
for n in sys.argv[1:]:
  t=time.time(); i=cv2.imread(D+n+'.jpg')[...,::-1]; x=((cv2.resize(i,(1024,1024),interpolation=cv2.INTER_AREA)/255.-[.485,.456,.406])/[.229,.224,.225]).astype('f4').transpose(2,0,1)[None]
  y=1/(1+np.exp(-S.run(None,{S.get_inputs()[0].name:x})[-1][0,0])); cv2.imwrite(D+n+'-mask.png',cv2.resize((y*255).astype('u1'),i.shape[1::-1],interpolation=cv2.INTER_CUBIC)); print(n,round(time.time()-t),flush=True)
