import { useEffect, useMemo, useState } from 'react'
import type { FormEvent } from 'react'
import { createClient, type Session, type SupabaseClient } from '@supabase/supabase-js'

type Draft = {
  content_id: string
  version: number
  learning_language: string
  explanation_language: string
  cefr_level: string
  updated_at: string
  latest_decision: 'approved' | 'rejected' | null
}
type Review = { decision: string; notes: string | null; reviewer_id: string; reviewed_at: string }
type Word = { id: string; word: string; meaning: string; example: string; translation: string; partOfSpeech: string }
type Pack = {
  contentId: string
  status: 'draft' | 'approved'
  reviewRequiredBeforePublication: boolean
  words: Word[]
}

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL as string | undefined
const supabaseKey = import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined
const client: SupabaseClient | null = supabaseUrl && supabaseKey
  ? createClient(supabaseUrl, supabaseKey, { auth: { persistSession: true, autoRefreshToken: true } })
  : null

function errorMessage(error: unknown) {
  return error instanceof Error ? error.message : 'Beklenmeyen bir hata oluştu.'
}

export default function App() {
  const [session, setSession] = useState<Session | null>(null)
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [drafts, setDrafts] = useState<Draft[]>([])
  const [selected, setSelected] = useState<Draft | null>(null)
  const [payload, setPayload] = useState('')
  const [history, setHistory] = useState<Review[]>([])
  const [note, setNote] = useState('')
  const [message, setMessage] = useState('')
  const [busy, setBusy] = useState(false)
  const [newId, setNewId] = useState('')
  const [newLearning, setNewLearning] = useState('en')
  const [newExplanation, setNewExplanation] = useState('tr')
  const [newLevel, setNewLevel] = useState('A1')
  const [wordDraft, setWordDraft] = useState<Word>({ id: '', word: '', meaning: '', example: '', translation: '', partOfSpeech: 'noun' })
  const [bulkText, setBulkText] = useState('')

  useEffect(() => {
    if (!client) return
    client.auth.getSession().then(({ data }) => setSession(data.session))
    const { data } = client.auth.onAuthStateChange((_event, next) => setSession(next))
    return () => data.subscription.unsubscribe()
  }, [])

  const roleHelp = useMemo(() => 'Bu hesapta içerik paneli yetkisi bulunamadı. Yönetici, hesabınıza güvenli sunucu üzerinden content_editor, content_reviewer veya content_admin rolü vermelidir.', [])

  async function loadDrafts() {
    if (!client) return
    const { data, error } = await client.rpc('list_learning_content_drafts')
    if (error) throw error
    setDrafts((data ?? []) as Draft[])
  }

  useEffect(() => {
    if (!session || !client) return
    loadDrafts().catch((error) => setMessage(errorMessage(error)))
  }, [session])

  async function signIn(event: FormEvent) {
    event.preventDefault()
    if (!client) return
    setBusy(true); setMessage('')
    try {
      const { error } = await client.auth.signInWithPassword({ email, password })
      if (error) throw error
    } catch (error) { setMessage(errorMessage(error)) }
    finally { setBusy(false) }
  }

  async function openDraft(draft: Draft) {
    if (!client) return
    setBusy(true); setMessage('')
    try {
      const [{ data, error }, historyResult] = await Promise.all([
        client.rpc('get_learning_content_draft', { p_content_id: draft.content_id, p_version: draft.version }),
        client.rpc('get_learning_content_review_history', { p_content_id: draft.content_id, p_version: draft.version }),
      ])
      if (error) throw error
      if (historyResult.error) throw historyResult.error
      setSelected(draft)
      setPayload(JSON.stringify(data, null, 2))
      setHistory((historyResult.data ?? []) as Review[])
      setNote('')
    } catch (error) { setMessage(errorMessage(error)) }
    finally { setBusy(false) }
  }

  async function createDraft(event: FormEvent) {
    event.preventDefault()
    if (!client) return
    const contentId = newId.trim()
    if (!contentId) { setMessage('İçerik kimliği gerekli.'); return }
    setBusy(true); setMessage('')
    try {
      const payload: Pack = { contentId, status: 'draft', reviewRequiredBeforePublication: true, words: [] }
      const { error } = await client.rpc('create_learning_content_pack_draft', {
        p_content_id: contentId, p_version: 1, p_learning_language: newLearning,
        p_explanation_language: newExplanation, p_cefr_level: newLevel, p_payload: payload,
      })
      if (error) throw error
      setMessage('Taslak oluşturuldu. Kelime ekleyebilir veya toplu aktarım yapabilirsiniz.')
      setNewId('')
      await loadDrafts()
      await openDraft({ content_id: contentId, version: 1, learning_language: newLearning, explanation_language: newExplanation, cefr_level: newLevel, updated_at: new Date().toISOString(), latest_decision: null })
    } catch (error) { setMessage(errorMessage(error)) }
    finally { setBusy(false) }
  }

  function addWord(event: FormEvent) {
    event.preventDefault()
    try {
      const parsed: unknown = JSON.parse(payload)
      if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) throw new Error('Paket JSON nesnesi olmalı.')
      const pack = parsed as Record<string, unknown>
      if (!Array.isArray(pack.words)) throw new Error('Paketin words alanı dizi olmalı.')
      const word = Object.fromEntries(Object.entries(wordDraft).map(([key, value]) => [key, value.trim()])) as Word
      if (Object.values(word).some(value => !value)) throw new Error('Kelimenin tüm alanları doldurulmalı.')
      const words = pack.words as Word[]
      if (words.some(item => item.id === word.id || item.word?.trim().toLocaleLowerCase() === word.word.toLocaleLowerCase())) {
        throw new Error('Bu kelime kimliği veya kelime zaten pakette bulunuyor.')
      }
      setPayload(JSON.stringify({ ...pack, words: [...words, word] }, null, 2))
      setWordDraft({ id: '', word: '', meaning: '', example: '', translation: '', partOfSpeech: 'noun' })
      setMessage('Kelime editöre eklendi. Kalıcı olması için değişiklikleri yeni sürüm olarak kaydedin.')
    } catch (error) { setMessage(errorMessage(error)) }
  }

  function importWords(event: FormEvent) {
    event.preventDefault()
    try {
      const parsed: unknown = JSON.parse(bulkText)
      if (!Array.isArray(parsed) || parsed.length === 0) throw new Error('JSON, en az bir kelime içeren dizi olmalı.')
      const required = ['id', 'word', 'meaning', 'example', 'translation', 'partOfSpeech'] as const
      const imported = parsed.map((item, index) => {
        if (!item || typeof item !== 'object' || Array.isArray(item)) throw new Error(`${index + 1}. kayıt nesne değil.`)
        const candidate = item as Record<string, unknown>
        const word = Object.fromEntries(required.map(key => [key, typeof candidate[key] === 'string' ? (candidate[key] as string).trim() : ''])) as Word
        if (Object.values(word).some(value => !value)) throw new Error(`${index + 1}. kayıtta zorunlu alan eksik.`)
        return word
      })
      const ids = new Set<string>()
      const vocabulary = new Set<string>()
      const current = JSON.parse(payload) as Record<string, unknown>
      if (!Array.isArray(current.words)) throw new Error('Mevcut paketin words alanı dizi değil.')
      for (const item of current.words as Word[]) {
        ids.add(item.id)
        vocabulary.add(item.word.trim().toLocaleLowerCase())
      }
      for (const word of imported) {
        const normalized = word.word.toLocaleLowerCase()
        if (ids.has(word.id) || vocabulary.has(normalized)) throw new Error(`Tekrarlanan kelime veya kimlik: ${word.word}`)
        ids.add(word.id); vocabulary.add(normalized)
      }
      setPayload(JSON.stringify({ ...current, words: [...current.words, ...imported] }, null, 2))
      setBulkText('')
      setMessage(`${imported.length} kelime editöre aktarıldı. Kalıcılaştırmak için yeni sürüm oluşturun.`)
    } catch (error) { setMessage(errorMessage(error)) }
  }

  async function createNextVersion() {
    if (!client || !selected) return
    setBusy(true); setMessage('')
    try {
      let parsed: unknown
      try { parsed = JSON.parse(payload) } catch { throw new Error('JSON biçimi geçersiz.') }
      if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) throw new Error('İçerik paketi JSON nesnesi olmalı.')
      if ((parsed as Record<string, unknown>).contentId !== selected.content_id) throw new Error('contentId, seçili paket kimliğiyle eşleşmeli.')
      const nextPayload = {
        ...(parsed as Record<string, unknown>),
        status: 'draft',
        reviewRequiredBeforePublication: true,
      }
      const { error } = await client.rpc('create_learning_content_pack_draft', {
        p_content_id: selected.content_id, p_version: selected.version + 1,
        p_learning_language: selected.learning_language,
        p_explanation_language: selected.explanation_language,
        p_cefr_level: selected.cefr_level, p_payload: nextPayload,
      })
      if (error) throw error
      setMessage('Yeni sürüm taslağı oluşturuldu. Önceki sürüm değişmeden korundu.')
      await loadDrafts()
      await openDraft({ ...selected, version: selected.version + 1, latest_decision: null, updated_at: new Date().toISOString() })
    } catch (error) { setMessage(errorMessage(error)) }
    finally { setBusy(false) }
  }

  async function review(decision: 'approved' | 'rejected') {
    if (!client || !selected) return
    setBusy(true); setMessage('')
    try {
      const { error } = await client.rpc('review_learning_content_pack', {
        p_content_id: selected.content_id, p_version: selected.version,
        p_decision: decision, p_notes: note || null,
      })
      if (error) throw error
      setMessage(decision === 'approved' ? 'İnceleme onaylandı.' : 'İçerik reddedildi.')
      await openDraft(selected)
      await loadDrafts()
    } catch (error) { setMessage(errorMessage(error)) }
    finally { setBusy(false) }
  }

  async function publish() {
    if (!client || !selected) return
    setBusy(true); setMessage('')
    try {
      let parsed: unknown
      try { parsed = JSON.parse(payload) } catch { throw new Error('JSON biçimi geçersiz.') }
      if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) throw new Error('İçerik paketi JSON nesnesi olmalı.')
      if ((parsed as Record<string, unknown>).contentId !== selected.content_id) throw new Error('contentId, seçili paket kimliğiyle eşleşmeli.')
      const { error } = await client.rpc('publish_learning_content_pack', {
        p_content_id: selected.content_id, p_version: selected.version,
      })
      if (error) throw error
      setMessage('Yayınlama isteği tamamlandı.')
      setSelected(null); setPayload('')
      await loadDrafts()
    } catch (error) { setMessage(errorMessage(error)) }
    finally { setBusy(false) }
  }

  if (!client) return <main className="setup"><section className="panel"><span className="eyebrow">WORDMASTER / ADMIN</span><h1>Yapılandırma gerekli</h1><p>Paneli çalıştırmak için admin-web klasöründe .env dosyası oluşturup Supabase proje URL'si ve anon/publishable anahtarını ekleyin.</p><code>cp .env.example .env</code><p>Service-role anahtarını buraya veya tarayıcıya kesinlikle koymayın.</p></section></main>

  if (!session) return <main className="setup"><form className="panel login" onSubmit={signIn}><span className="eyebrow">WORDMASTER / ADMIN</span><h1>İçerik yönetimi</h1><p>Yetkili editör ve uzman girişi.</p><label>E-posta<input type="email" value={email} onChange={e => setEmail(e.target.value)} required /></label><label>Şifre<input type="password" value={password} onChange={e => setPassword(e.target.value)} required /></label><button disabled={busy}>{busy ? 'Giriş yapılıyor…' : 'Giriş yap'}</button>{message && <p className="notice">{message}</p>}</form></main>

  return <main className="shell">
    <header className="topbar"><div><span className="eyebrow">WORDMASTER / CONTENT OPERATIONS</span><h1>İçerik yönetimi</h1></div><div className="user"><span>{session.user.email}</span><button className="secondary" onClick={() => client.auth.signOut()}>Çıkış</button></div></header>
    {message && <div className="notice" role="status">{message}</div>}
    <div className="layout">
      <aside className="panel">
        <div className="section-head"><div><h2>Taslaklar</h2><p>İnceleme bekleyen içerikler</p></div><button className="secondary" onClick={() => loadDrafts().catch(e => setMessage(errorMessage(e)))}>Yenile</button></div>
        {drafts.length === 0 ? <p className="muted">{roleHelp}</p> : drafts.map(draft => <button key={draft.content_id + draft.version} className={'draft ' + (selected?.content_id === draft.content_id && selected.version === draft.version ? 'active' : '')} onClick={() => openDraft(draft)}><strong>{draft.content_id}</strong><span>{draft.learning_language.toUpperCase()} → {draft.explanation_language.toUpperCase()} · {draft.cefr_level} · v{draft.version}</span><small>{draft.latest_decision ? 'Son karar: ' + draft.latest_decision : 'İnceleme bekliyor'}</small></button>)}
        <form className="create" onSubmit={createDraft}><h3>Yeni taslak</h3><label>İçerik kimliği<input value={newId} onChange={e => setNewId(e.target.value)} placeholder="en-tr-a1-unit-02" required /></label><div className="three"><label>Öğrenme dili<input value={newLearning} onChange={e => setNewLearning(e.target.value)} maxLength={8} required /></label><label>Açıklama dili<input value={newExplanation} onChange={e => setNewExplanation(e.target.value)} maxLength={8} required /></label><label>Seviye<select value={newLevel} onChange={e => setNewLevel(e.target.value)}>{['A1','A2','B1','B2','C1','C2'].map(x => <option key={x}>{x}</option>)}</select></label></div><button disabled={busy}>Taslak oluştur</button></form>
      </aside>
      <section className="panel editor">
        {!selected ? <div className="empty"><h2>Bir taslak seçin</h2><p>İçeriğin JSON verisini, uzman kararlarını ve yayınlama durumunu burada yönetin.</p></div> : <>
          <div className="section-head"><div><h2>{selected.content_id}</h2><p>{selected.learning_language.toUpperCase()} → {selected.explanation_language.toUpperCase()} · {selected.cefr_level} · sürüm {selected.version}</p></div><span className="status">DRAFT</span></div>
          <label>İçerik paketi JSON<textarea spellCheck={false} value={payload} onChange={e => setPayload(e.target.value)} rows={15} /></label>
          <form className="word-form" onSubmit={addWord}>
            <div className="section-head"><div><h3>Kelime ekle</h3><p>Yeni kelime JSON paketine eklenir; kaydetmek için yeni sürüm oluşturun.</p></div></div>
            <div className="word-grid">
              <label>Kimlik<input value={wordDraft.id} onChange={e => setWordDraft(v => ({ ...v, id: e.target.value }))} placeholder="en-a1-026" required /></label>
              <label>Kelime<input value={wordDraft.word} onChange={e => setWordDraft(v => ({ ...v, word: e.target.value }))} placeholder="achieve" required /></label>
              <label>Tür<input value={wordDraft.partOfSpeech} onChange={e => setWordDraft(v => ({ ...v, partOfSpeech: e.target.value }))} placeholder="verb" required /></label>
              <label>Türkçe anlam<input value={wordDraft.meaning} onChange={e => setWordDraft(v => ({ ...v, meaning: e.target.value }))} placeholder="başarmak" required /></label>
              <label>Örnek cümle<input value={wordDraft.example} onChange={e => setWordDraft(v => ({ ...v, example: e.target.value }))} placeholder="She worked hard to achieve her goal." required /></label>
              <label>Çeviri<input value={wordDraft.translation} onChange={e => setWordDraft(v => ({ ...v, translation: e.target.value }))} placeholder="Hedefine ulaşmak için çok çalıştı." required /></label>
            </div>
            <button className="secondary" disabled={busy}>Pakete kelime ekle</button>
          </form>
          <form className="word-form" onSubmit={importWords}>
            <div className="section-head"><div><h3>Toplu kelime aktarımı</h3><p>JSON dizisi yapıştırın. Her kayıtta altı zorunlu alan kontrol edilir.</p></div></div>
            <textarea spellCheck={false} rows={7} value={bulkText} onChange={e => setBulkText(e.target.value)} placeholder={'[\n  {"id":"en-a1-027","word":"achieve","meaning":"başarmak","example":"I can achieve my goal.","translation":"Hedefime ulaşabilirim.","partOfSpeech":"verb"}\n]'} />
            <button className="secondary" disabled={busy || !bulkText.trim()}>Kelime listesini içe aktar</button>
          </form>
          <label>Uzman notu<input value={note} onChange={e => setNote(e.target.value)} placeholder="İnceleme notu (isteğe bağlı)" /></label>
          <div className="actions"><button className="secondary" disabled={busy} onClick={createNextVersion}>Değişiklikleri yeni sürüm olarak kaydet</button><button className="secondary" disabled={busy} onClick={() => review('rejected')}>Reddet</button><button className="secondary" disabled={busy} onClick={() => review('approved')}>Onayla</button><button disabled={busy} onClick={publish}>Yayınla</button></div>
          <h3>İnceleme geçmişi</h3>
          {history.length === 0 ? <p className="muted">Henüz inceleme kaydı yok.</p> : history.map((item, i) => <article className="review" key={item.reviewer_id + item.reviewed_at + i}><strong>{item.decision === 'approved' ? 'Onaylandı' : 'Reddedildi'}</strong><span>{new Date(item.reviewed_at).toLocaleString('tr-TR')}</span>{item.notes && <p>{item.notes}</p>}</article>)}
          <p className="muted">Yayınlama kararı sunucu tarafında yeniden doğrulanır. JSON editöründeki değişiklikler mevcut sürümü değiştirmez; yeni sürüm oluşturma akışı gereklidir.</p>
        </>}
      </section>
    </div>
  </main>
}
