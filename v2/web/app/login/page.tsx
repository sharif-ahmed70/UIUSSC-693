import { LoginForm } from './LoginForm'

export default async function LoginPage({ searchParams }: { searchParams: Promise<{ next?: string }> }) {
  const { next } = await searchParams
  return (
    <section className="grid gap-5">
      <div className="grid gap-2">
        <h1 className="text-2xl font-bold">লগইন</h1>
        <p className="text-muted">ইমেইলে একটি কোড যাবে। সেটা দিলেই লগইন হয়ে যাবে।</p>
      </div>
      <div className="rounded-xl bg-sheet p-5 shadow-[0_1px_0_var(--color-line)]">
        <LoginForm next={next ?? '/blood'} />
      </div>
    </section>
  )
}
