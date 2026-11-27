import { redirect } from 'next/navigation'

// The public website comes in a later milestone; for now the root opens the blood service.
export default function Home() {
  redirect('/blood')
}
