import Link from 'next/link'
import AdminActionForm from '@/components/admin/AdminActionForm'
import AdminHeader from '@/components/admin/AdminHeader'
import EmptyAdminState from '@/components/admin/EmptyAdminState'
import StatusBadge from '@/components/admin/StatusBadge'
import { createChecklistTemplateAction } from '@/features/checklist-templates/actions'
import { getChecklistTemplates } from '@/features/checklist-templates/queries'

export default async function ChecklistTemplatesPage(){
  const templates = await getChecklistTemplates()
  return (
    <div className="space-y-6">
      <AdminHeader title="Checklist templates" description="Create reusable event playbooks, then review and tailor them before publication." />
      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
        <h2 className="text-xl font-extrabold text-uiussc-charcoal">Create template</h2>
        <div className="mt-4 max-w-2xl">
          <AdminActionForm action={createChecklistTemplateAction} submitLabel="Create template" fields={
            <div className="grid gap-3">
              <input name="title" required placeholder="Template title" className="min-h-10 rounded-md border border-slate-200 px-3 py-2 text-sm" />
              <input name="eventType" required placeholder="Template key, e.g. old_age_home_visit" className="min-h-10 rounded-md border border-slate-200 px-3 py-2 text-sm" />
              <textarea name="description" placeholder="Purpose and recommended use" className="min-h-20 rounded-md border border-slate-200 p-3 text-sm" />
            </div>
          } />
        </div>
      </section>
      <section className="grid gap-4 md:grid-cols-2">
        {templates.length === 0 ? <EmptyAdminState message="No checklist templates are available." /> : templates.map((template) => (
          <Link key={template.id} href={`/admin/checklist-templates/${template.id}`} className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5 transition hover:border-uiussc-orange">
            <div className="flex items-center justify-between gap-3"><StatusBadge status={template.status} /><span className="text-xs font-bold text-slate-500">{template.taskCount} tasks</span></div>
            <h2 className="mt-3 text-xl font-extrabold text-uiussc-charcoal">{template.title}</h2>
            <p className="mt-2 text-sm leading-6 text-slate-600">{template.description ?? 'No description provided.'}</p>
            <p className="mt-3 text-xs font-bold text-slate-500">{template.eventType}</p>
          </Link>
        ))}
      </section>
    </div>
  )
}
