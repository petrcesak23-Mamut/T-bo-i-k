import assert from 'node:assert/strict'
import { DEMO_FACILITIES as D } from './src/data/demo'
import { DEFAULT_CATEGORIES as C } from './src/data/categories'
import { buildChecklist, readiness } from './src/lib/checklist'
import { calcCost, calcNights } from './src/lib/pricing'
const fac = (id: string) => D.find((x) => x.id === id)!
const cat = (id: string) => C.find((x) => x.id === fac(id).categoryId)!
const txt = (id: string) => buildChecklist(fac(id), cat(id)).map((i) => i.section + ' | ' + i.text + ' | ' + i.priority)

// 1) pitná voda NEZJIŠTĚNA -> kritické upozornění (demo-2)
assert(txt('demo-2').some((t) => /Pitná voda: údaj NEZJIŠTĚN/.test(t) && t.endsWith('critical')))
// 2) plně vybavená kuchyň (demo-3 klubovna: kitchen ANO + dishes ANO) -> bez „Zajistit chybějící nádobí“ a „Společné nádobí“
assert(!txt('demo-3').some((t) => /nádobí/i.test(t)), 'nádobí by nemělo být u plně vybavené kuchyně')
// 3) bez sprch -> náhradní hygiena; bez elektřiny -> osvětlení
assert(txt('demo-1').some((t) => /Nejsou sprchy/.test(t)))
assert(txt('demo-1').some((t) => /Není elektřina/.test(t)))
// 4) tábořiště má stavbu tábora, klubovna ne
assert(txt('demo-1').some((t) => /Nářadí na stavbu tábora/.test(t)))
assert(!txt('demo-3').some((t) => /Nářadí na stavbu tábora/.test(t)))
// 5) zimní základna -> kontrola vytápění a paliva
assert(txt('demo-4').some((t) => /vytápění a palivo/.test(t)))
// 6) chybějící ceník (demo-11) -> NEZJIŠTĚNO, žádný vymyšlený součet
const trip: any = { children: 10, adults: 2, leaders: 1, nights: 2 }
const c11 = calcCost(fac('demo-11'), trip)
assert.equal(c11.total, undefined); assert(c11.missing.length > 0)
// 7) výpočet demo-5: 10 dětí*350*2 + (1 dosp.)*450*2 ... leaders 1 bez ceny vedoucího -> dospělí všichni za dospělou cenu
const c5 = calcCost(fac('demo-5'), trip)
assert.equal(c5.childCost, 10 * 350 * 2); assert.equal(c5.adultCost, 2 * 450 * 2); assert.equal(c5.total, 7000 + 1800)
assert.equal(c5.perPerson, 8800 / 12)
// 8) noci
assert.equal(calcNights('2027-05-14', '2027-05-16'), 2); assert.equal(calcNights('2027-05-16', '2027-05-14'), undefined)
// 9) připravenost: neověřené důležité údaje se počítají
const r = readiness({ checklist: buildChecklist(fac('demo-2'), cat('demo-2')) } as any, fac('demo-2'), cat('demo-2'))
assert(r.unverifiedImportant.includes('Pitná voda') && r.unverifiedImportant.includes('Pravidla rozdělávání ohně'))
assert.equal(r.percent, 0)
console.log('ALL RULE TESTS PASSED')
