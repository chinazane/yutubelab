const test=require('node:test')
const assert=require('node:assert/strict')
const yt=require('youtube-transcript')
const load=require('./captions')
test('transient error and empty result recover on the next attempt',async t=>{
 const mock=t.mock.method(yt,'fetchTranscript',async()=>[{text:'日本語'}])
 mock.mock.mockImplementationOnce(async()=>{throw Error('Network')},0)
 mock.mock.mockImplementationOnce(async()=>[],1)
 assert.equal((await load('test',new AbortController().signal))[0].text,'日本語')
 assert.equal(mock.mock.callCount(),3)
})
for(const [status,error] of [[422,new yt.YoutubeTranscriptNotAvailableLanguageError('ja',['en'],'test')]]){
 test('reports '+status+' without retrying',async t=>{
 const mock=t.mock.method(yt,'fetchTranscript',async()=>{throw error})
 await assert.rejects(load('test',new AbortController().signal),{status})
 assert.equal(mock.mock.callCount(),1)
 })
}
test('Auto accepts the first track and explicit choices request the exact language',async t=>{
 const mock=t.mock.method(yt,'fetchTranscript',async(id,opts)=>[{lang:opts.lang||'en',text:'test'}])
 const signal=new AbortController().signal
 for(const lang of ['auto','ja','es','ar','zh-Hant']){
 const track=await load('test',signal,lang)
 assert.equal(track[0].lang,lang==='auto'?'en':lang)
 }
 assert.equal(mock.mock.callCount(),5)
})
test('a 90-second first download fits inside the overall deadline',async t=>{
 const deadline=AbortSignal.timeout(240000)
 let budget
 const original=AbortSignal.timeout.bind(AbortSignal)
 t.mock.method(AbortSignal,'timeout',ms=>{budget=ms;return original(ms)})
 t.mock.method(yt,'fetchTranscript',async()=>{
  assert.ok(budget>=90000&&budget<240000)
  return [{text:'long lesson'}]
 })
 assert.equal((await load('test',deadline))[0].text,'long lesson')
})
test('reports a YouTube login requirement instead of missing subtitles',async t=>{
 t.mock.method(global,'fetch',async url=>url.includes('/watch?')
  ?new Response('var ytInitialPlayerResponse = {"playabilityStatus":{"status":"LOGIN_REQUIRED"}};')
  :Response.json({}))
 await assert.rejects(load('ewHktqEnxTQ',new AbortController().signal),{status:403})
})
test('empty timed text uses the watch page caption track',async t=>{
 const player={playabilityStatus:{status:'OK'},captions:{playerCaptionsTracklistRenderer:{captionTracks:[{baseUrl:'https://www.youtube.com/api/timedtext',languageCode:'ja'}]}}}
 let count=0
 t.mock.method(global,'fetch',async url=>{
 if(url.includes('/watch?'))return new Response('var ytInitialPlayerResponse = '+JSON.stringify(player)+';')
 if(url.includes('/timedtext'))return new Response(count++?'<text start="1" dur="2">日本語</text>':'')
 return Response.json(player)
 })
 const result=await load('ewHktqEnxTQ',new AbortController().signal)
 assert.equal(result[0].text,'日本語')
 assert.equal(count,2)
})

test('429 stops fallback and pauses new lookups until Retry-After expires',async t=>{
 let now=Date.now()
 t.mock.method(Date,'now',()=>now)
 const request=t.mock.method(global,'fetch',async()=>new Response('',{status:429,headers:{'Retry-After':'90'}}))
 const signal=new AbortController().signal
 await assert.rejects(load('ewHktqEnxTQ',signal),{status:429,retryAfter:90})
 now+=30000
 await assert.rejects(load('pjHy2h8oKf8',signal),{status:429,retryAfter:60})
 assert.equal(request.mock.callCount(),1)
 now+=60001
 t.mock.method(yt,'fetchTranscript',async()=>[{text:'ready'}])
 assert.equal((await load('pjHy2h8oKf8',signal))[0].text,'ready')
})
test('watch page 429 without Retry-After uses a 60-second pause',async t=>{
 delete require.cache[require.resolve('./captions')]
 const lookup=require('./captions')
 const request=t.mock.method(global,'fetch',async url=>url.includes('/watch?')
  ?new Response('Too many requests',{status:429}):Response.json({}))
 await assert.rejects(lookup('ewHktqEnxTQ',new AbortController().signal),{status:429,retryAfter:60})
 assert.equal(request.mock.callCount(),2)
})
