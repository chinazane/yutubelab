let nextRequest=0
function failure(message,status=422,retryAfter){
 return Object.assign(Error(message),{status,retryAfter})
}

module.exports=async function fallback(error,id,lang,signal){
 const key=process.env.SUPADATA_API_KEY?.trim()
 if(error.status!==429||!key||signal.aborted)throw error
 const now=Date.now()
 if(now<nextRequest)throw failure('Transcript fallback is busy.',429,Math.ceil((nextRequest-now)/1000))
 nextRequest=now+1000
 const url=new URL('https://api.supadata.ai/v1/transcript')
 url.searchParams.set('url','https://www.youtube.com/watch?v='+id)
 url.searchParams.set('mode','native')
 url.searchParams.set('text','false')
 const language=lang.split('-')[0]
 if(lang!=='auto')url.searchParams.set('lang',language)
 try{
  const response=await fetch(url,{headers:{'x-api-key':key},redirect:'error',
   signal:AbortSignal.any([signal,AbortSignal.timeout(20000)])})
  if(response.status===429){
   const seconds=Number(response.headers.get('retry-after'))||60
   nextRequest=Date.now()+seconds*1000
   throw failure('The fallback provider is limiting requests.',429,seconds)
  }
  if([401,402,403].includes(response.status))
   throw failure('The transcript fallback could not authenticate or has no credits. Check the Render settings.')
  if(response.status!==200)throw failure('No existing transcript was returned by the fallback provider. Try attaching subtitles.')
  const {content,lang:detected}=await response.json()
  if(!Array.isArray(content)||!content.length)throw failure('No timed captions available. Attach an SRT or VTT file.')
  const source=detected||content[0].lang||lang
  if(lang!=='auto'&&source.split('-')[0]!==language)
   throw failure('The selected language is unavailable. Try Auto or attach subtitles.')
  return content.map(({text,offset,duration})=>{
   if(typeof text!=='string'||!Number.isFinite(offset)||!Number.isFinite(duration))throw failure('Invalid caption data from the fallback provider.')
   return {text,offset,duration,lang:source,unit:'ms'}
  })
 }catch(err){
  if(err.status)throw err
  throw failure('The transcript fallback did not respond. Retry later or attach subtitles.',429,60)
 }
}
