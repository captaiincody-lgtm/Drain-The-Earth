// Runs inside the web version (tools/export_scene.py loads it with Playwright) and dumps every
// hand-built model — robot, tools, tanks, depot stages, shack, landmarks, props and sea life — with
// its exact geometry and materials, so the Godot version uses the very same shapes.
(()=>{
const geos=[],geoIx=new Map(),mats=[],matIx=new Map(),keyOf=new Map();
const b64=a=>{const u=new Uint8Array(a.buffer,a.byteOffset,a.byteLength);let s='';for(let i=0;i<u.length;i+=8192)s+=String.fromCharCode.apply(null,u.subarray(i,i+8192));return btoa(s)};
function geo(g){if(geoIx.has(g.uuid))return geoIx.get(g.uuid);const o={},A=g.attributes;
  o.pos=b64(Float32Array.from(A.position.array));if(A.normal)o.nrm=b64(Float32Array.from(A.normal.array));if(A.uv)o.uv=b64(Float32Array.from(A.uv.array));
  if(A.color)o.col=b64(Float32Array.from(A.color.array));if(A.aw)o.aw=b64(Float32Array.from(A.aw.array));if(g.index)o.idx=b64(Uint32Array.from(g.index.array));
  if(g.groups&&g.groups.length)o.groups=g.groups;
  geos.push(o);geoIx.set(g.uuid,geos.length-1);return geos.length-1;}
const texName=t=>!t?null:t===faceT?'face':t===glowTex?'glow':t===lblT?'label':t===fpTex?'foot':(t.image&&t.image.toDataURL?'img:'+t.image.toDataURL('image/png'):null);
function mat(m){if(Array.isArray(m))m=m[0];if(matIx.has(m.uuid))return matIx.get(m.uuid);
  const c=m.color?[m.color.r,m.color.g,m.color.b]:[1,1,1];
  const o={t:m.isMeshPhysicalMaterial?'phys':m.isMeshStandardMaterial?'std':m.isMeshBasicMaterial?'basic':m.isSpriteMaterial?'sprite':m.isPointsMaterial?'points':'shader',c,
    side:m.side,tr:!!m.transparent,op:m.opacity,dw:m.depthWrite,dt:m.depthTest,vc:!!m.vertexColors,add:m.blending===THREE.AdditiveBlending,tm:m.toneMapped!==false,map:texName(m.map),fog:m.fog!==false};
  if(m.isMeshStandardMaterial){o.r=m.roughness;o.m=m.metalness;o.flat=!!m.flatShading;o.e=[m.emissive.r,m.emissive.g,m.emissive.b];o.ei=m.emissiveIntensity;}
  if(m.customProgramCacheKey&&m.customProgramCacheKey!==THREE.Material.prototype.customProgramCacheKey){try{o.prog=m.customProgramCacheKey();}catch(e){}}
  if(m.polygonOffset)o.po=1;
  mats.push(o);matIx.set(m.uuid,mats.length-1);return mats.length-1;}
const r4=v=>Math.round(v*1e5)/1e5;
function node(o){const n={t:o.isInstancedMesh?'im':o.isMesh?'m':o.isSprite?'sp':o.isPoints?'pt':'g',p:o.position.toArray().map(r4),q:o.quaternion.toArray().map(r4),s:o.scale.toArray().map(r4)};
  if(!o.visible)n.v=0;if(keyOf.has(o))n.k=keyOf.get(o);if(o.castShadow)n.cs=1;if(o.renderOrder)n.ro=o.renderOrder;
  if(o.geometry&&!o.isSprite)n.g=geo(o.geometry);if(o.material)n.mt=mat(o.material);
  if(o.isInstancedMesh){n.n=o.count;n.im=b64(Float32Array.from(o.instanceMatrix.array.slice(0,o.count*16)));if(o.instanceColor)n.ic=b64(Float32Array.from(o.instanceColor.array.slice(0,o.count*3)));}
  const ch=o.children.filter(c=>!skip.has(c)).map(node);if(ch.length)n.ch=ch;return n;}
function tagRobot(r,pre){for(const k in r){const v=r[k];if(v&&v.isObject3D)keyOf.set(v,pre+k);else if(Array.isArray(v))v.forEach((x,i)=>{if(x&&x.isObject3D)keyOf.set(x,pre+k+'.'+i);});}
  for(const k in r.M){const m=r.M[k];m.__key=pre+'M.'+k;}}
const skip=new Set([terrain,patch,water,pts,sky,label,ripIM,intake.m,pourS.m,whirl,fpIM,snow,shadowBlob,R.g,...interns.map(r=>r.g),...rays.map(r=>r.m),...KINDS.map(k=>k.im),...SPECIES.map(s=>s.im),...pumpMeshes]);
if(stage.cur)skip.add(stage.cur.g);if(stage.old)skip.add(stage.old.g);if(typeof pipe!=='undefined'&&pipe)skip.add(pipe);
scene.traverse(o=>{if(o.isLight)skip.add(o);});
const out={};
// ---- the robot, every tool and every tank ----
const sv={arm:S.arm,tank:S.tank};
tagRobot(R,'R.');
out.matKeys={};for(const k in R.M)out.matKeys[k]=mat(R.M[k]);
out.robot=node(R.g);
out.tanks=[];for(let t=0;t<TANKS.length;t++){S.tank=t;buildTank();keyOf.set(TK.fill,'TK.fill');if(TK.swirl)keyOf.set(TK.swirl,'TK.swirl');
  out.tanks.push({tank:node(R.tankG),hose:node(R.hoseT),prop:R.prop.position.toArray(),fmax:TK.fmax,axis:TK.axis,hasFill:!!TK.fill,swirl:!!TK.swirl});}
out.arms=[];for(let a=0;a<ARMS.length;a++){S.arm=a;buildArm();if(TL.spin)keyOf.set(TL.spin,'TL.spin');if(TL.squash)keyOf.set(TL.squash,'TL.squash');if(TL.crank)keyOf.set(TL.crank,'TL.crank');
  out.arms.push({tool:node(R.tool),nozzle:R.nozzle.position.toArray(),scoop:R.scoop.visible});}
S.tank=sv.tank;S.arm=sv.arm;builtArm=builtTank=-1;buildTools();
tagRobot(interns[0],'I.');keyOf.set(interns[0].cupW,'I.cupW');out.intern=node(interns[0].g);
// ---- depot stages ----
const si=stage.i;out.stages=[];
for(let i=0;i<STAGES.length;i++){setStage(i,false);const st=stage.cur;keyOf.set(st.wm,'ST.wm');skip.delete(st.g);
  out.stages.push({node:node(st.g),full:st.full,r:st.r,lab:st.lab,dump:st.dump,pour:st.pour,col:colStage.map(c=>Object.assign({},c))});scene.remove(st.g);}
stage.cur=null;setStage(si,false);skip.add(stage.cur.g);
// ---- the world's fixed models ----
keyOf.set(hut,'hut');keyOf.set(radio,'radio');keyOf.set(dial,'dial');flames.forEach((f,i)=>keyOf.set(f,'flame.'+i));keyOf.set(straw,'straw');keyOf.set(bh,'bh');keyOf.set(mars,'mars');keyOf.set(cfac,'cfac');
tankers.forEach((t,i)=>keyOf.set(t,'tanker.'+i));keyOf.set(birdIM,'birds');keyOf.set(cloudIM,'clouds');SECRETS.forEach(s=>keyOf.set(s.mesh,'sec.'+s.id));
out.world=scene.children.filter(o=>!skip.has(o)).map(node);
out.pump=node(pumpMesh());
out.secrets=SECRETS.map(s=>({id:s.id,k:s.k,x:s.x,y:s.y,z:s.z,name:s.name,tier:s.tier,tape:s.tape}));
out.radio=RADIO_POS.toArray();out.torches=TORCH;out.vents=vents;
const cs=new Set();for(const a of colStatic.values())for(const c of a)cs.add(c);out.colStatic=[...cs];
// ---- streamed props and sea life: shapes only (placement runs in Godot) ----
out.kinds=KINDS.map(K=>({g:geo(K.im.geometry),mt:mat(K.im.material),per:K.per,cast:K.im.castShadow,color:!!K.im.instanceColor}));
out.species=SPECIES.map(s=>({k:s.k,g:geo(s.geo),mt:mat(s.im.material),n:s.n,cast:s.im.castShadow}));
out.footGeo=geo(fpG);out.ringGeo=geo(ripG);
out.geos=geos;out.mats=mats;
return JSON.stringify(out);})()
