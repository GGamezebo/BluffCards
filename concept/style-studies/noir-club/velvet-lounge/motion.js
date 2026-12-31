/* Portrait study, coordinates in the original 941 x 1672 painting. */
(() => {
const canvas = document.querySelector('#scene')
const ctx = canvas.getContext('2d')
const foreground=document.createElement("canvas")
foreground.width=941
foreground.height=720
const room = document.querySelector('#room')
const city = new Image()
city.src = 'skyline.png'

// The velvet, chips, lamp and chair stay on the near side of the glass.
const lounge = new Path2D(`M0 247 Q54 232 117 252 L171 413 Q171 426 65 426 L65 444
Q84 452 64 458 C163 447 253 461 271 474 C317 473 320 499 330 568
Q397 556 401 602 L392 615 L378 619 L365 669 Q497 668 664 673
C698 628 731 628 783 618 C805 607 846 607 941 535 V725 H0 Z`)
const trophy = new Path2D(`M337 270 C342 242 594 240 604 269 L604 290
Q612 299 617 280 C634 230 707 248 699 316
C688 400 545 445 565 481 Q563 490 556 479 Q553 472 559 462
L504 518 Q510 529 500 534 L496 537 Q495 574 524 591 Q536 590 534 599
Q544 600 551 616 L566 619 L576 660 L579 665 L579 671 L365 672 L365 662
L378 619 L391 616 Q398 600 409 599 Q408 591 417 591 Q449 576 446 537
Q432 533 440 518 L383 462 Q392 483 376 484
C405 441 242 408 241 305 C239 246 309 232 324 283 Q330 298 337 288 Z
M325 313 Q313 311 310 295 C298 261 248 275 269 339
C286 388 341 417 374 449 Q328 382 325 313 Z
M616 313 Q630 313 632 295 C645 260 692 279 671 338
C654 390 597 419 566 449 Q610 382 616 313 Z`)
const spade = new Path2D('M472 312 C462 325 449 332 452 345 Q457 358 469 349 L465 362 H480 L475 349 Q490 358 492 345 C494 335 480 323 472 312 Z')
const moon = new Path2D('M-17 17 C7 24 25 -6 9 -21 C30 -8 20 30 -17 17')
const skyShade = ctx.createLinearGradient(0,100,0,688)
for (const [at,color] of [[0,'#010e18'],[.16,'#010e18ec'],[.48,'#011a3338'],[.78,'#001c3540'],[1,'#011222a8']]) skyShade.addColorStop(at,color)
const sideShade = ctx.createLinearGradient(0,0,941,0)
for(const [at,color] of [[0,'#070e15'],[.27,'#081321ce'],[.63,'#00162b0c'],[1,'#00122b38']]) sideShade.addColorStop(at,color)
function glow(x,y,w,h,rgb,power) {
  ctx.save()
  ctx.translate(x,y)
  ctx.scale(w,h)
  const g=ctx.createRadialGradient(0,0,0,0,0,1)
  g.addColorStop(0,'rgba('+rgb+','+power+')')
  g.addColorStop(1,'rgba('+rgb+',0)')
  ctx.fillStyle=g
  ctx.fillRect(-1,-1,2,2)
  ctx.restore()
}
function windowView(x,y) {
  ctx.drawImage(city,-170-47*x,64-23*y,1320,660)
  ctx.fillStyle=skyShade
  ctx.fillRect(0,0,941,704)
  ctx.fillStyle=sideShade
  ctx.fillRect(0,0,941,704)
  ctx.save()
  ctx.translate(774-54*x,246-30*y)
  glow(0,0,85,85,'156,206,255',.15)
  ctx.fillStyle='#ffe2ae'
  ctx.fill(moon)
  ctx.restore()
  ctx.save()
  ctx.translate(-15*x,-8*y)
  ctx.fillStyle='#020e19'
  for(const [p,w] of [[202,14],[377,9],[591,11],[694,15],[916,13]]) ctx.fillRect(p,142,w,560)
  ctx.fillRect(0,581,965,12)
  ctx.restore()
  const shade=ctx.createLinearGradient(0,140,0,291)
  shade.addColorStop(0,'#010e18')
  shade.addColorStop(1,'#010e1800')
  ctx.fillStyle=shade
  ctx.fillRect(0,0,941,291)
  glow(55,373,297,255,'208,108,29',.29)
  ctx.drawImage(foreground,0,0)
}

function prepareForeground(){
  const front=foreground.getContext('2d')
  for(const mask of [lounge,trophy]){
    front.save()
    front.clip(mask,'evenodd')
    front.drawImage(room,0,0)
    front.restore()
  }
}

// Each flute narrows towards the stem. Reflected window strips converge there.
const bowl = new Path2D('M336 278 Q469 244 604 278 Q622 398 502 519 H439 Q318 395 336 278Z')
bowl.addPath(spade)
function metal(x,y) {
  ctx.save()
  ctx.clip(trophy,'evenodd')
  ctx.globalCompositeOperation='screen'
  ctx.save()
  ctx.clip(bowl,'evenodd')
  const light=481+114*x+18*y
  glow(light,380+92*y,70,178,'255,220,155',.27)
  for (const [i,center] of [350,397,470,543,590].entries()) {
    const pos=center+(x*23+y*6)*((i===0||i===4) ? .42 : 1)
    const strength=.13+.54*Math.exp(-Math.pow((center-light)/61,2))
    ctx.save()
    ctx.translate(pos,272)
    ctx.transform(1,0,(470+(pos-470)*.19-pos)/249,1,0,0)
    const g=ctx.createLinearGradient(-26,0,26,0)
    for (const [stop,alpha] of [[0,0],[.26,.08],[.45,.42],[.5,1],[.57,.55],[.85,.07],[1,0]]) {
      g.addColorStop(stop,'rgba('+(i<2?'255,181,90':'255,241,209')+','+alpha*strength+')')
    }
    ctx.fillStyle=g
    ctx.fillRect(-26,-16,52,265)
    ctx.restore()
  }
  ctx.restore()
  glow(479+108*x,252+17*x*x,40,13,'255,232,170',.95)
  glow(479-59*x,596-3*y,32,7,'255,209,137',.8)
  glow(472+16*x,561+y*26,9,53,'255,235,189',.62)
  for(const side of [-1,1]) {
    glow(470+side*193+28*x,275+27*y,46,33,'255,229,175',.42+.26*x*side)
    glow(471+side*209,341-52*y,37,42,'255,213,157',.46)
  }
  ctx.restore()
  ctx.save()
  ctx.globalCompositeOperation='screen'
  glow(470-329*x,684+7*x*x,73,3,'255,178,84',.67)
  ctx.restore()
}
function render(x,y) {
  ctx.clearRect(0,0,941,720)
  windowView(x,y)
  metal(x,y)
}

// Follow the same 14 degree travel, smoothing and recentering as the game's Tilt.
const limit=14*Math.PI/180
const reduced=matchMedia('(prefers-reduced-motion: reduce)')
let x=0,y=0,tx=0,ty=0,frame=0,last=0,drag=null,pose=null,sensor=false
let ready=false
function tick(now) {
  frame=0
  if (!ready || document.hidden) return
  const dt=Math.min(.06,Math.max(.001,(now-last)/1000))
  last=now
  if(sensor) {
    tx*=Math.exp(-dt/4.5)
    ty*=Math.exp(-dt/4.5)
    if(Math.hypot(tx,ty)<.004) tx=ty=0
  }
  const blend=1-Math.exp(-dt/(sensor ? .16 : .105))
  x+=(tx-x)*blend
  y+=(ty-y)*blend
  render(x,y)
  if(Math.abs(tx-x)+Math.abs(ty-y)>.001 || sensor && (tx||ty)) wake()
}
function wake() {
  if(!frame&&ready&&!document.hidden) frame=requestAnimationFrame(tick)
}
function target(a,b,motion=false) {
  sensor=motion
  const radius=Math.max(1,Math.hypot(a,b))
  tx=a/radius
  ty=b/radius
  wake()
}
function point(e){
  const r=canvas.getBoundingClientRect()
  target((e.clientX-r.left)/r.width*2-1,(e.clientY-r.top)/r.height*2-1)
}
canvas.onpointerdown=e=>{
  drag=e.pointerId
  canvas.setPointerCapture(drag)
  point(e)
}
window.addEventListener('pointermove',e=>{
  if(e.pointerId===drag) point(e)
  else if(e.pointerType==='mouse'&&!reduced.matches&&drag===null){
    const r=canvas.getBoundingClientRect()
    target(2*(e.clientX-r.left)/r.width-1,2*(e.clientY-r.top)/r.height-1)
  }
})
canvas.onlostpointercapture=()=>{drag=null;pose=null;target(0,0)}
document.documentElement.onpointerleave=()=>{if(drag===null)target(0,0)}
function reset(){pose=null;target(0,0)}
window.addEventListener('blur',reset)
document.addEventListener('visibilitychange',reset)
screen.orientation?.addEventListener('change',reset)
reduced.addEventListener('change',reset)

function quaternion(alpha,beta,gamma){
  const z=alpha*Math.PI/360, a=beta*Math.PI/360,b=gamma*Math.PI/360
  const c=Math.cos,s=Math.sin
  return [c(z)*s(a)*c(b)-s(z)*c(a)*s(b),c(z)*c(a)*s(b)+s(z)*s(a)*c(b),
    s(z)*c(a)*c(b)+c(z)*s(a)*s(b),c(z)*c(a)*c(b)-s(z)*s(a)*s(b)]
}
function orient(e){
  if(document.hidden||drag!==null||reduced.matches||!Number.isFinite(e.beta)||!Number.isFinite(e.gamma))return
  const q=quaternion(e.alpha||0,e.beta,e.gamma), prev=pose
  pose=q
  if(!prev){target(0,0,true);return}
  const [a,b,c,d]=prev,[i,j,k,l]=q
  const sign=Math.sign(a*i+b*j+c*k+d*l)
  const u=2*sign*(d*i-a*l-b*k+c*j)
  const v=2*sign*(d*j-b*l-c*i+a*k)
  if(Math.hypot(u,v)>.7)return reset()
  const angle=(screen.orientation?.angle||window.orientation||0)*Math.PI/180
  const dx=(v*Math.cos(angle)+u*Math.sin(angle))/limit
  const dy=(u*Math.cos(angle)-v*Math.sin(angle))/limit
  if(Math.abs(dx)+Math.abs(dy)>.0001) target((sensor?tx:0)+dx,(sensor?ty:0)+dy,true)
}
const orientation=window.DeviceOrientationEvent
if(orientation?.requestPermission){
  canvas.addEventListener('click',async()=>{
    try {
      if(await orientation.requestPermission()==='granted') window.addEventListener('deviceorientation',orient)
    } catch { /* Touch dragging remains available. */ }
  },{once:true})
}else window.addEventListener('deviceorientation',orient)
Promise.all([room.decode(),city.decode()]).then(()=>{prepareForeground();ready=true;wake()})
})()
