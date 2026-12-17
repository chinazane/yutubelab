const app=require('express')()
const captionTrack=require('./captions')
app.get('/:id',async(req,res)=>{
 const {id}=req.params
 if(!/^[\w-]{11}$/.test(id))return res.sendStatus(400)
 try{
 const signal=AbortSignal.timeout(240000)
 res.json(await captionTrack(id,signal,req.query.lang||'auto'))
 }catch(err){res.status(err.status||502).json({error:err.message,retryAfter:err.retryAfter})}
})
app.listen(Number(process.env.CAPTION_PORT||3143),'127.0.0.1')
