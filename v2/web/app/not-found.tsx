import Link from 'next/link'
import { Display, Page } from '@/components/content'

export default function NotFound() {
  return (
    <Page>
      <div className="grid gap-4">
        <Display className="text-3xl">পাতাটি পাওয়া যায়নি</Display>
        <p className="text-muted">লিংকটি ভুল, অথবা পাতাটি সরিয়ে ফেলা হয়েছে।</p>
        <div className="flex flex-wrap gap-4">
          <Link href="/" className="font-semibold underline underline-offset-4">হোমপেজে যান</Link>
          <Link href="/campaigns" className="font-semibold underline underline-offset-4">ক্যাম্পেইন দেখুন</Link>
        </div>
      </div>
    </Page>
  )
}
