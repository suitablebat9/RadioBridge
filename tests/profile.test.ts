import {test,expect} from 'bun:test';
import {emptyProfile,newMapping,parseProfile} from '../src/engine';
test('profile round-trips every supported mapping parameter',()=>{const p={...emptyProfile(),mappings:[{...newMapping('1:48:29','key'),calibration:{min:12,center:1000,max:2010}}]};expect(parseProfile(JSON.parse(JSON.stringify(p)))).toEqual(p);});
test('malformed imported profiles fail closed',()=>{const base=emptyProfile(),m=newMapping('x','key');for(const p of [null,[],{}, {...base,version:2},{...base,name:''},{...base,mouseSpeed:Infinity},{...base,mappings:[{...m,key:'__proto__'}]},{...base,mappings:[{...m,target:'shell'}]},{...base,mappings:[{...m,deadzone:1}]},{...base,mappings:[{...m,curve:NaN}]},{...base,mappings:[{...m,calibration:{min:5,center:2,max:1}}]},{...base,mappings:[m,m]}])expect(()=>parseProfile(p)).toThrow();});
test('unknown fields do not survive import',()=>{expect(parseProfile({...emptyProfile(),command:'malicious'})).toEqual(emptyProfile());});
