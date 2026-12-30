// Writes the game's sound lessons from Engclaw's, so there is one source:
//   bun tools/build_sounds.ts [path to the engclaw repository, by default ../engclaw]
// data/sounds.json holds the lessons, the sounds of every line and the numbers of the rules;
// data/articulation.json the tongue poses and mouth shapes; tests/data/sound_cases.json what
// Engclaw's own code answers, which the game's tests hold its copy to. The sounds of the lines come
// from the espeak-ng that the Engclaw checkout bundles.
import { resolve } from 'node:path'

const root = resolve(import.meta.dir, '..')
const engclaw = resolve(root, process.argv[2] ?? '../engclaw')
const game = `${engclaw}/packages/game/src`
const desktop = `${engclaw}/apps/desktop`
const articulation = await import(`${desktop}/src/renderer/src/lib/articulation.ts`)
const viseme = await import(`${desktop}/src/renderer/src/lib/viseme.ts`)
const mouth = await import(`${desktop}/src/renderer/src/lib/mouth-sync.ts`)
const { CachedPhonemizer } = await import(`${engclaw}/packages/pronounce/src/phonemizer.ts`)
const { EspeakProcess } = await import(`${desktop}/src/utility/espeak.ts`)
const { resolveEspeak } = await import(`${desktop}/src/utility/espeak-binary.ts`)
const { SOUND_LANDS, SOUNDS } = await import(`${game}/sounds.ts`)
const rules = await import(`${game}/sound-run.ts`)
const { CORRECT_SCORE_THRESHOLD } = await import(`${game}/attempt.ts`)

const lessons = {
  rules: {
    listen_rounds: rules.LISTEN_ROUNDS,
    correct_score: CORRECT_SCORE_THRESHOLD,
    sentence_hit_ratio: rules.SENTENCE_HIT_RATIO,
    skip_after_misses: rules.SKIP_AFTER_MISSES,
    stars: {
      three: {
        min_listen: rules.SOUND_STAR_RULES.three.minListen,
        extra_attempts: rules.SOUND_STAR_RULES.three.extraAttempts,
      },
      two: {
        min_listen: rules.SOUND_STAR_RULES.two.minListen,
        extra_attempts: rules.SOUND_STAR_RULES.two.extraAttempts,
      },
    },
  },
  sounds: SOUND_LANDS.flatMap((land: any) =>
    land.sounds.map((s: any) => ({
      id: s.id,
      family: land.id,
      phone: s.phone,
      ipa: s.ipa,
      example: s.example,
      pairs: s.pairs,
      words: s.words,
      sentence: s.sentence,
    })),
  ),
}

const phonemizer = new CachedPhonemizer(
  new EspeakProcess(resolveEspeak(process.env, undefined, undefined, `${desktop}/resources`)),
)
const lines: Record<string, unknown> = {}
for (const sound of SOUNDS)
  for (const line of [...sound.words, sound.sentence])
    lines[line] = (await phonemizer.getPhonemesWithWordMapping(line)).map((w: any) => ({
      word: w.word,
      sounds: w.phones.flatMap(articulation.ipaPhones),
    }))
phonemizer.dispose()
Object.assign(lessons, { lines })

const shapes = {
  rest: articulation.REST_POSE,
  poses: articulation.POSES,
  diphthongs: articulation.DIPHTHONGS,
  visemes: viseme.VISEMES,
  compounds: viseme.COMPOUNDS,
  durations: viseme.DURATIONS,
  default_ms: viseme.phoneDuration(''),
}

// Movements as Engclaw times them: on its own, placed on a clip, replayed, and held.
const movements = [
  [['θ', 'æ', 'ŋ', 'k'], {}],
  [['θ', 'aɪ', 'ɑɹ'], { delayMs: 80, durationMs: 900 }],
  [['θ'], { playId: 1, holdPhones: ['θ'] }],
  [['s', 'ɪ'], { playId: 2, delayMs: 40, durationMs: 700, holdPhones: ['θ'] }],
  [['eɪ'], { playId: 0, holdPhones: ['eɪ'] }],
].map(([phones, options]: any) => ({
  phones,
  options,
  frames: mouth
    .movement(phones, { playId: 0, ...options })
    .map((f: any) => [f.phone, f.viseme, f.ms, f.pose.ty, f.pose.jaw]),
}))
const samples = [0, 0.01, 0, 0.5, -0.8, 0.2, 0.02, 0]
const span = mouth.voicedSpan({ samples: new Float32Array(samples), sampleRate: 8, rate: 1 })
const spelled = ['/ˈθæŋk/', 'aɪəɹ', 'ju.ˈtʃuːz', 'd͡ʒoʊ'].map((ipa) => [ipa, articulation.ipaPhones(ipa)])

const verdicts = []
for (const kind of ['word', 'sentence'])
  for (const score of [20, CORRECT_SCORE_THRESHOLD - 1, CORRECT_SCORE_THRESHOLD, 90])
    for (let total = 0; total <= 5; total++)
      for (let hits = 0; hits <= total; hits++)
        verdicts.push([kind, score, total, hits, rules.judgeLine(kind, score, { total, hits })])

const stars = []
for (let listen = 0; listen <= rules.LISTEN_ROUNDS; listen++)
  for (let attempts = 6; attempts <= 14; attempts++)
    stars.push([listen, attempts, 6, rules.soundStars(listen, attempts, 6)])

// One whole lesson, event by event, with what should hold after each.
const sound = SOUNDS[0]
let run = rules.newSoundRun(sound, () => 0.3)
const script: unknown[] = []
const send = (event: any) => {
  run = rules.soundRunReducer(run, event)
  script.push({
    event,
    state: {
      stage: run.stage,
      queue: run.queue,
      misses: run.misses,
      attempts: run.attempts,
      passed: run.scores.length,
      can_skip: rules.canSkip(run),
    },
  })
}
const say = (verdict: string, score: number) => send({ type: 'attempt', verdict, score })
send({ type: 'start' })
send({ type: 'to-say' })
for (const round of run.rounds) send({ type: 'answer', choice: round.answer })
send({ type: 'to-say' })
send({ type: 'later' })
say('sound', 30)
say('unclear', 40)
send({ type: 'later' })
say('passed', 70)
say('passed', 90)
send({ type: 'advance' })
while (run.stage === 'say') {
  say('passed', 80)
  send({ type: 'advance' })
}
say('sound', 60)
send({ type: 'later' })
say('passed', 66)
send({ type: 'advance' })
say('passed', 99)
const result = rules.soundRunResult(run)

const save = (path: string, data: unknown) =>
  Bun.write(resolve(root, path), JSON.stringify(data, null, '\t') + '\n')
await save('data/sounds.json', lessons)
await save('data/articulation.json', shapes)
await save('tests/data/sound_cases.json', {
  verdicts,
  stars,
  movements,
  span: { samples, rate: 8, delay_ms: span.delayMs, duration_ms: span.durationMs },
  spelled,
  lesson: { sound: sound.id, script, result: { stars: result.stars, avg_score: result.avgScore } },
})
console.log(`${lessons.sounds.length} sounds`)
