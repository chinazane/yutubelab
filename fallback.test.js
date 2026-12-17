const test=require('node:test')
const assert=require('node:assert/strict')
const fallback=require('./fallback')
const signal=new AbortController().signal
const limited=Object.assign(Error('YouTube limit'),{status:429})
const id='ewHktqEnxTQ'
test('only a configured 429 uses the provider',async t=>{
 const original=process.env.SUPADATA_API_KEY
 t.after(()=>{if(original===undefined)delete process.env.SUPADATA_API_KEY;else process.env.SUPADATA_API_KEY=original})
 const request=t.mock.method(global,'fetch',async(url,opts)=>{
  assert.equal(url.origin,'https://api.supadata.ai')
  assert.equal(url.searchParams.get('mode'),'native')
  assert.equal(url.searchParams.get('lang'),'ja')
  assert.equal(url.searchParams.get('url'),'https://www.youtube.com/watch?v='+id)
  assert.equal(opts.headers['x-api-key'],'test-only')
  return Response.json({content:[{text:'日本語',offset:4279,duration:7001,lang:'ja'}]})
 })
 delete process.env.SUPADATA_API_KEY
 await assert.rejects(fallback(limited,id,'ja',signal),limited)
 process.env.SUPADATA_API_KEY='test-only'
 await assert.rejects(fallback(Error('other'),id,'ja',signal),/other/)
 assert.equal(request.mock.callCount(),0)
 assert.deepEqual(await fallback(limited,id,'ja',signal),[{text:'日本語',offset:4279,duration:7001,lang:'ja',unit:'ms'}])
 await assert.rejects(fallback(limited,id,'ja',signal),{status:429})
 assert.equal(request.mock.callCount(),1)
})
