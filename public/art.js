{
const c=document.querySelector('canvas').getContext('2d')
let seed=127
const r=()=> (seed=seed*16807%2147483647)/2147483647
function dot(x,y,w,h,color,a=0){c.fillStyle=color;c.beginPath();c.ellipse(x,y,w,h,a,0,7);c.fill()}
function path(d,color){c.fillStyle=color;c.fill(new Path2D(d))}
let sky=c.createLinearGradient(0,0,0,630)
sky.addColorStop(0,'#70bdd1');sky.addColorStop(.72,'#ffebcd');sky.addColorStop(1,'#ffbd91')
c.fillStyle=sky;c.fillRect(0,0,1400,788)
dot(1010,208,94,94,'#ff7456')
for(let i=0;i<40;i++)dot(r()*1400,180+r()*260,30+r()*155,r()*7,'#fff9df88')
path('M50 567 Q400 469 602 249 L677 249 Q895 474 1290 567Z','#6086a1')
path('M50 567 Q400 469 602 249 L644 249 L568 374 580 332 410 485 480 402Z','#9bb5c1')
path('M451 386 Q552 306 602 249 L677 249 Q754 329 842 383 L737 334 761 372 673 306 691 360 645 305 607 350 617 311 546 380 570 332Z','#fff6e8')
for(let i=0;i<3;i++){
let y=530+i*35
for(let x=0;x<1450;x+=5){let h=Math.abs(x-700)*.18+22*Math.sin(x/75+i*3)+r()*11
c.fillStyle=['#658494','#416b78','#224e56'][i];c.fillRect(x,y-h,6,200)}}
c.fillStyle='#71b2b7';c.fillRect(0,600,1400,200)
for(let i=0;i<450;i++)dot(r()*1400,600+r()*190,r()*60,r()*3,i%2?'#ffefd399':'#32687770')
for(let i=0;i<80;i++){let x=r()*1400;dot(x,590-r()*20,20,13,i%2?'#ed9b99':'#ffccc0')}
c.save();c.translate(1130,0)
c.fillStyle='#332e38';c.fillRect(-5,92,10,225)
for(let i=0;i<8;i++)dot(0,131+i*10,8+i,4,'#332e38')
for(let i=0;i<4;i++){
c.save();c.translate(0,222+i*101);c.scale(.77+i*.11,1)
c.fillStyle='#c83926';c.fillRect(-82,48,164,120)
for(let j=-3;j<=3;j++){c.fillStyle='#542e32';c.fillRect(j*22-7,70,14,48);c.fillStyle='#ffc984';c.fillRect(j*22-6,80,11,27)}
path('M-169 35 Q-92 54 0 -38 Q92 54 169 35 L132 69 H-132Z','#253944')
path('M-169 35 Q-110 70 169 35 L135 55 H-135Z','#49616a')
c.fillStyle='#fa682f';c.fillRect(-130,67,260,8);c.restore()}
c.restore()
function flowers(x,y,size){
for(let i=0;i<55;i++){let dx=(r()-.5)*size,dy=(r()-.5)*size*.68
dot(x+dx,y+dy,5+r()*size*.12,5+r()*size*.09,['#be5764','#eb8086','#ffa6a6','#ffccc0','#ffe2d4'][Math.floor(r()*3+1-dy/size*3)]||'#ffe2d4',r()*4)}}
path('M0 370 Q90 165 423 107 L670 0 610 0 395 80 165 108 288 0 108 0 0 161Z','#442e39')
for(let i=0;i<65;i++){let x=r()*780;flowers(x,r()*310*(1-x/780)-55,120+r()*95)}
for(let i=0;i<70;i++){let x=r()*1400;flowers(x,810-Math.pow(Math.abs(x-700)/700,3)*r()*330,160)}
for(let i=0;i<56;i++)dot(r()*1400,r()*740,4+r()*10,4,'#ffdad1',r()*5)
for(let i=0;i<65000;i++){c.fillStyle=r()<.5?'#fff1':'#1132';c.fillRect(r()*1400,r()*788,1.6,1.6)}
}
