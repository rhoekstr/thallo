/* Wraps H.264 frames in an MP4 file. The browser makes the frames; this only writes the container around them.
   frames: [{data,key}] in order, each shown for one tick of rate. setup is the decoder's own description, color its color space. */
const text=s=>Uint8Array.from(s,c=>c.charCodeAt(0)),u16=v=>[v>>8&255,v&255],u32=v=>[v>>>24,v>>>16&255,v>>>8&255,v&255],zeros=n=>new Array(n).fill(0);
function join(parts){const out=new Uint8Array(parts.reduce((n,p)=>n+p.length,0));let at=0;for(const p of parts){out.set(p,at);at+=p.length}return out}
const box=(name,...parts)=>{const body=join(parts);return join([u32(body.length+8),text(name),body])};
const full=(name,flags,...parts)=>box(name,u32(flags),...parts);
const GRID=[0x10000,0,0,0,0x10000,0,0,0,0x40000000].flatMap(u32); /* no turn, no scaling */
const PRIMARIES={bt709:1,bt470bg:5,smpte170m:6},CURVES={bt709:1,smpte170m:6,'iec61966-2-1':13},MATRIX={rgb:0,bt709:1,bt470bg:5,smpte170m:6};

export function mp4({width,height,rate,frames,setup,color}){
 const n=frames.length,keys=frames.flatMap((f,i)=>f.key?[i+1]:[]),size=frames.reduce((s,f)=>s+f.data.length,0);
 const tagged=color&&PRIMARIES[color.primaries]&&CURVES[color.transfer]&&MATRIX[color.matrix]!==undefined;
 const colr=tagged?box('colr',text('nclx'),u16(PRIMARIES[color.primaries]),u16(CURVES[color.transfer]),u16(MATRIX[color.matrix]),[color.fullRange?128:0]):[];
 const entry=box('avc1',zeros(6),u16(1),zeros(16),u16(width),u16(height),u32(0x480000),u32(0x480000),u32(0),u16(1),zeros(32),u16(24),u16(0xffff),box('avcC',setup),colr);
 /* all the frames sit in one run, so one address is enough */
 const table=at=>box('stbl',full('stsd',0,u32(1),entry),full('stts',0,u32(1),u32(n),u32(1)),full('stss',0,u32(keys.length),keys.flatMap(u32)),full('stsc',0,u32(1),u32(1),u32(n),u32(1)),full('stsz',0,u32(0),u32(n),frames.flatMap(f=>u32(f.data.length))),full('stco',0,u32(1),u32(at)));
 const head=at=>join([box('ftyp',text('isom'),u32(512),text('isomiso2avc1mp41')),box('moov',
  full('mvhd',0,u32(0),u32(0),u32(rate),u32(n),u32(0x10000),u16(0x100),zeros(10),GRID,zeros(24),u32(2)),
  box('trak',full('tkhd',3,u32(0),u32(0),u32(1),u32(0),u32(n),zeros(16),GRID,u32(width*65536),u32(height*65536)),
   box('mdia',full('mdhd',0,u32(0),u32(0),u32(rate),u32(n),u16(0x55c4),u16(0)),full('hdlr',0,u32(0),text('vide'),zeros(12),text('Video\0')),
    box('minf',full('vmhd',1,zeros(8)),box('dinf',full('dref',0,u32(1),full('url ',1))),table(at)))))]);
 const at=head(0).length+8;return join([head(at),u32(size+8),text('mdat'),...frames.map(f=>f.data)])}
