import Link from 'next/link'
import {
  campaignStatus, dateBn, daysLeftBn, mediaUrl, rangeBn, statusBn,
  type Campaign, type CampaignStatus, type Update,
} from '@/lib/content'

const chipTone: Record<CampaignStatus, string> = {
  running: 'bg-club text-white',
  upcoming: 'bg-club-soft text-club',
  ended: 'bg-ground text-muted',
  completed: 'bg-go-soft text-go',
}

export function StatusChip({ c }: { c: Campaign }) {
  const s = campaignStatus(c)
  return (
    <span className={`inline-block rounded-full px-3 py-0.5 text-sm font-semibold ${chipTone[s]}`}>
      {statusBn[s]}{s === 'running' && `, ${daysLeftBn(c.ends_on)}`}
    </span>
  )
}

export const Display = ({ as: Tag = 'h1', className = '', children }: { as?: 'h1' | 'h2' | 'h3'; className?: string; children: React.ReactNode }) => (
  <Tag className={`font-[family-name:var(--font-display)] font-bold leading-tight ${className}`}>{children}</Tag>
)

export function CampaignCard({ c }: { c: Campaign }) {
  return (
    <Link href={`/campaigns/${c.slug}`} className="group grid overflow-hidden rounded-xl border border-line bg-sheet hover:border-ink">
      {c.cover_path && (
        // eslint-disable-next-line @next/next/no-img-element
        <img src={mediaUrl(c.cover_path)} alt="" className="aspect-[16/9] w-full object-cover" loading="lazy" />
      )}
      <div className="grid gap-1.5 p-4">
        <span><StatusChip c={c} /></span>
        <Display as="h3" className="text-xl group-hover:text-club">{c.title}</Display>
        <p className="text-[15px] text-muted">{rangeBn(c.starts_on, c.ends_on)}। {c.location}</p>
      </div>
    </Link>
  )
}

export function UpdateRow({ u }: { u: Update }) {
  return (
    <li>
      <Link href={`/updates/${u.slug}`} className="grid gap-0.5 rounded-lg px-1 py-2 hover:bg-sheet">
        <span className="text-sm text-muted">
          {u.kind === 'notice' ? 'নোটিশ' : 'খবর'}{u.is_pinned ? ', পিন করা' : ''}। {dateBn(u.published_at ?? u.created_at)}
        </span>
        <span className="font-semibold">{u.title}</span>
      </Link>
    </li>
  )
}

export function Page({ children }: { children: React.ReactNode }) {
  return <main className="mx-auto grid max-w-5xl gap-10 px-4 pb-8 pt-8">{children}</main>
}
