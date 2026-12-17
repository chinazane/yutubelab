const yt=require('youtube-transcript')

let limitedUntil=0
function rateLimit(header){
 const now=Date.now()
 const delay=header&&/^\d+$/.test(header)?Number(header)*1000:Date.parse(header)-now
 limitedUntil=Math.max(limitedUntil,now+(delay>0?delay:60000))
}
function checkLimit(){
 const retryAfter=Math.ceil((limitedUntil-Date.now())/1000)
 if(retryAfter>0)throw Object.assign(Error('YouTube is limiting this server’s caption requests.'),{status:429,retryAfter})
}

async function captionTrack(id,signal,language='auto'){
 for(let attempt=0;attempt<3;attempt++){
  checkLimit()
  // Give slow first downloads two minutes. The last attempt uses the remaining overall budget.
  const timeout=attempt===2?signal:AbortSignal.any([signal,AbortSignal.timeout(attempt===0?120000:60000)])
  let status,stage,playability
  const started=Date.now()
  const options={lang:language==='auto'?undefined:language,fetch:async(url,opts)=>{
   checkLimit()
   stage=new URL(url).pathname
   const response=await fetch(url,{...opts,signal:timeout})
   status=response.status
   if(status===429){
    rateLimit(response.headers.get('retry-after'))
    checkLimit()
   }
   if(stage==='/watch'&&response.ok){
    const page=await response.text()
    playability=yt.YoutubeTranscript.parseInlineJson(page,'ytInitialPlayerResponse')?.playabilityStatus?.status
    return new Response(page)
   }
   return response
  }}
  try{
   // The library treats an empty timed-text response as success and skips its watch-page fallback.
   let track=await yt.fetchTranscript(id,options)
   if(!track.length&&stage==='/api/timedtext')track=await yt.YoutubeTranscript.fetchViaWebPage(id,id,options)
   if(track.length)return track
   throw Error('Empty track')
  }catch(error){
   console.warn('Caption lookup',id,attempt+1,stage,status,playability,error.constructor.name,error.cause?.code||error.name,Date.now()-started+'ms')
   if(status===429||error instanceof yt.YoutubeTranscriptTooManyRequestError){
    if(limitedUntil<=Date.now())rateLimit()
    checkLimit()
   }
   if(status===403||playability==='LOGIN_REQUIRED')
    throw Object.assign(Error('YouTube refused the server’s caption request. The embedded player can still work. Attach a subtitle file to continue.'),{status:403})
   if(error instanceof yt.YoutubeTranscriptNotAvailableLanguageError)
    throw Object.assign(Error('This caption language is unavailable. Try Auto or attach subtitles. '+(error.message.match(/Available languages:.*/)?.[0]||'')),{status:422})
   if(attempt===2||signal.aborted){
    if(timeout.aborted)throw Object.assign(Error('The YouTube caption request timed out.'),{status:504})
    if(status===200&&error instanceof yt.YoutubeTranscriptDisabledError)
     throw Object.assign(Error('YouTube returned no caption tracks. Attach an SRT or VTT file.'),{status:422})
    if(!status)throw Object.assign(Error('No response from YouTube. Check the server connection and retry.'),{status:502})
    throw Object.assign(Error('YouTube did not deliver captions after retries. Try again later or attach subtitles.'),{status:502})
   }
   await new Promise(resolve=>setTimeout(resolve,1000*(attempt+1)))
  }
 }
}
module.exports=captionTrack
