const app=require('express')(), captionTrack=require('./captions')
const fallback=require('./fallback')
const fs=require('node:fs/promises')
const validLanguage=code=>typeof code==='string'&&/^[a-z]{2,3}(-[a-zA-Z0-9]{2,8}){0,3}$/.test(code)
const pending=new Map()
function captions(id,lang){
 const key=id+':'+lang
 if(!pending.has(key))pending.set(key,loadCaptions(id,lang).finally(()=>pending.delete(key)))
 return pending.get(key)
}
async function loadCaptions(id,lang){
 const key=lang==='ja'?id:id+'.'+lang
 const path=__dirname+'/.captions/'+key+'.json'
 if(lang==='auto'){
 try{return JSON.parse(await fs.readFile(__dirname+'/.captions/'+id+'.json','utf8'))}catch{}
 }
 try{return JSON.parse(await fs.readFile(path,'utf8'))}catch{}
 const signal=AbortSignal.timeout(240000)
 let track
 try{
 if(process.env.MIMILAB_SEPARATE_CAPTIONS==='1'){
 const response=await fetch('http://127.0.0.1:'+(process.env.CAPTION_PORT||3143)+'/'+id+'?lang='+lang,{signal})
 if(!response.ok){
 const result=await response.json().catch(()=>({}))
 throw Object.assign(Error(result.error||'Caption service unavailable.'),{status:response.status,retryAfter:result.retryAfter})
 }
 track=await response.json()
 }else{
 track=await captionTrack(id,signal,lang)
 }
 }catch(err){track=await fallback(err,id,lang,signal)}
 if(track.length){
 try{
 await fs.mkdir(__dirname+'/.captions',{recursive:true})
 await fs.writeFile(path,JSON.stringify(track))
 }catch(err){console.warn('Caption cache unavailable',err.code)}
 }
 return track
}
const {toHiragana,toRomaji}=require('wanakana')
const {translate}=require('@vitalets/google-translate-api')
if(process.env.LOCAL_PORT)app.use((req,res,next)=>{
 const origin=req.headers.origin
 if(/^http:\/\/(localhost|127\.0\.0\.1):314[125]$/.test(origin||'')){
 res.set('Access-Control-Allow-Origin',origin)
 res.set('Access-Control-Allow-Headers','Content-Type')
 if(req.method==='OPTIONS')return res.sendStatus(204)
 }
 next()
})
app.use(require('express').static('public'),require('express').json({limit:'1mb'}))
app.get('/icons.js',(_,res)=>res.sendFile(__dirname+'/node_modules/lucide/dist/umd/lucide.min.js'))
require('kuromoji').builder({dicPath:'node_modules/kuromoji/dict'}).build((err,tokenizer)=>{
 if(err) throw err
 app.post('/lesson',async({body:{id,lines,lang='auto'}},res)=>{
 try{
 if(lang!=='auto'&&!validLanguage(lang))return res.status(400).json({error:'Invalid language code.'})
 if(id && !/^[\w-]{11}$/.test(id)) throw Error()
 if(!id)res.set('X-MimiLab-Captions','2')
 if(!id) lines=require('./lesson.json').map(([text,zh,note],i)=>({text,zh,note,t:i*5}))
 else if(!lines){
 let track
 try{track=await captions(id,lang)}
 catch(err){
 if(err.status===502)res.set('X-Caption-Attempts','3')
 if(err.retryAfter)res.set('Retry-After',String(err.retryAfter))
 if(err.status)return res.status(err.status).json({error:err.message,retryAfter:err.retryAfter})
 if(err.cause?.code==='ECONNREFUSED')return res.status(503).json({error:'New YouTube captions are temporarily offline. Saved lessons and SRT/VTT imports still work.'})
 if(err.name==='TimeoutError')return res.status(504).json({error:'YouTube did not respond within 4 minutes. Retry or attach an SRT or VTT file.'})
 return res.status(502).json({error:'Could not retrieve captions from YouTube. Retry or import the video with an SRT or VTT file.'})
 }
 lang=track[0]?.lang||lang
 const scale=track[0]?.unit==='ms'||track.some(c=>c.duration>100)||track.every(c=>Number.isInteger(c.duration)&&Number.isInteger(c.offset))&&track.some(c=>c.duration>30)?1000:1
 lines=track.map(c=>({text:c.text,t:c.offset/scale,end:(c.offset+c.duration)/scale}))
 }
 if(!lines.length)return res.status(422).json({error:'No captions returned. Import again with an SRT or VTT file.'})
 if(!id)lang='ja'
 else if(lang==='auto'&&/[ぁ-ゖァ-ヺ]/.test(lines.map(l=>l.text).join('')))lang='ja'
 if(!/^ja(-|$)/.test(lang))return res.json(lines.map(({text,t,end})=>({text,t,end,lang})))
 res.json(lines.map(line=>({...line,lang,words:tokenizer.tokenize(line.text).map(w=>{
 const s=w.surface_form,k=toHiragana(w.reading||s)
 return [s,/[一-龯々]/.test(s)?k:'',w.pos==='記号'?'':toRomaji(w.pronunciation&&w.pos==='助詞'?w.pronunciation:k),w.pos,w.basic_form==='*'?s:w.basic_form]
 })})))
 }catch{res.status(422).json({error:'Could not process the caption data. Check the subtitle file or try another video.'})}
 })
 app.post('/translate',async(req,res)=>{
 const {text,from,to}=req.body
 if(!Array.isArray(text)||!validLanguage(to)||(from!=='auto'&&!validLanguage(from)))return res.status(400).json([])
 try{res.json((await translate(text.join('\n'),{from,to,fetchOptions:{signal:AbortSignal.timeout(10000)}})).text.split('\n'))}
 catch{res.json([])}
 })
 if(!process.env.PORT&&!process.env.LOCAL_PORT)app.listen(3141,'127.0.0.1')
 const port=Number(process.env.PORT||process.env.LOCAL_PORT||3142)
 app.listen(port,process.env.PORT?'0.0.0.0':'127.0.0.1',()=>console.log('MimiLab listening on',port))
})
