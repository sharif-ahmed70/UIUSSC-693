import Link from 'next/link'
import {
  campaignStatus, daysLeft, formatDate, formatRange, mediaUrl, statusText,
  type Campaign, type CampaignStatus, type Update,
} from '@/lib/content'

const chipTone: Record<CampaignStatus, string> = {
  running: 'bg-positive text-white',
  upcoming: 'bg-club-soft text-club-ink',
  ended: 'bg-sand text-muted',
  completed: 'bg-sand text-ink ring-1 ring-ink/10',
}

export function StatusChip({ c }: { c: Campaign }) {
  const s = campaignStatus(c)
  return (
    <span className={`inline-block rounded-full px-3 py-1 text-xs font-bold ${chipTone[s]}`}>
      {statusText[s]}{s === 'running' && ` · ${daysLeft(c.ends_on)}`}
    </span>
  )
}

export const Display = ({ as: Tag = 'h1', className = '', children }: { as?: 'h1' | 'h2' | 'h3'; className?: string; children: React.ReactNode }) => (
  <Tag className={`font-[family-name:var(--font-display)] font-bold leading-tight tracking-tight ${className}`}>{children}</Tag>
)

// Section heading in the original style: small orange label, serif title.
export function SectionHead({ label, title, children }: { label: string; title: string; children?: React.ReactNode }) {
  return (
    <div className="grid gap-3">
      <p className="eyebrow">{label}</p>
      <Display as="h2" className="text-3xl sm:text-4xl">{title}</Display>
      {children && <div className="max-w-2xl text-muted">{children}</div>}
    </div>
  )
}

export function CampaignCard({ c }: { c: Campaign }) {
  return (
    <Link href={`/campaigns/${c.slug}`} className="home-card group grid overflow-hidden transition hover:-translate-y-0.5">
      {c.cover_path ? (
        // eslint-disable-next-line @next/next/no-img-element
        <img src={mediaUrl(c.cover_path)} alt="" className="aspect-[16/9] w-full object-cover" loading="lazy" />
      ) : (
        <div className="subtle-grid aspect-[16/9] w-full bg-[linear-gradient(135deg,#151312,#161b2a_55%,#ff6500)]" aria-hidden="true" />
      )}
      <div className="grid gap-2 p-5">
        <span><StatusChip c={c} /></span>
        <Display as="h3" className="text-xl group-hover:text-club-ink">{c.title}</Display>
        <p className="text-sm font-semibold text-muted">{formatRange(c.starts_on, c.ends_on)} · {c.location}</p>
      </div>
    </Link>
  )
}

export function UpdateRow({ u }: { u: Update }) {
  return (
    <li>
      <Link href={`/updates/${u.slug}`} className="grid gap-1 rounded-md px-2 py-3 transition hover:bg-sheet">
        <span className="text-xs font-bold uppercase tracking-[0.12em] text-muted">
          {u.kind === 'notice' ? 'Notice' : 'News'}{u.is_pinned ? ' · Pinned' : ''} · {formatDate(u.published_at ?? u.created_at)}
        </span>
        <span className="font-semibold">{u.title}</span>
      </Link>
    </li>
  )
}

export function Page({ children }: { children: React.ReactNode }) {
  return <main className="mx-auto grid max-w-6xl gap-14 px-4 pb-8 pt-10 sm:px-6">{children}</main>
}

// Dark page banner used at the top of inner public pages.
export function PageBanner({ label, title, children }: { label: string; title: string; children?: React.ReactNode }) {
  return (
    <section className="relative overflow-hidden bg-ink text-white">
      <div className="subtle-grid absolute inset-0 opacity-60" aria-hidden="true" />
      <div className="absolute inset-0 bg-[radial-gradient(circle_at_80%_10%,rgba(255,101,0,0.25),transparent_24rem)]" aria-hidden="true" />
      <div className="relative mx-auto grid max-w-6xl gap-3 px-4 py-12 sm:px-6 sm:py-16">
        <p className="eyebrow on-dark">{label}</p>
        <Display className="max-w-3xl text-4xl sm:text-5xl">{title}</Display>
        {children && <div className="max-w-2xl text-white/75">{children}</div>}
      </div>
    </section>
  )
}
