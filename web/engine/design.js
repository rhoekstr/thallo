/* The shared values, in the short names the engine uses. */
import design from'../shared/design.json'with{type:'json'};
import shapes from'../shared/starters.json'with{type:'json'};

export const THEMES=Object.fromEntries(Object.entries(design.themes).map(([k,v])=>[k,{n:v.name,d:v.dark,l:v.light}]));
export const RAINBOW=design.rainbow;
export const SPECTRUM={d:design.spectrum.dark,l:design.spectrum.light};
export const PEN=design.pens;
export const ORDER=design.styles;
export const COPIES=design.copies;
export const NAME={...design.names.styles,...design.names.pens,...design.names.mix,...design.names.by};
export const TIMING=design.timing;
export const CAMERA=design.camera; /* how many times closer it can come, and how long the way back takes */
export const HISTORY=design.history;
export const SAVING=design.saving; /* small, medium and large: the long side in pixels */
export const STARTS=shapes.starters;
export const HINT=shapes.hint;
/* the look a new visitor starts with, and what reset returns to */
export const base={strokes:[],...design.defaults};
