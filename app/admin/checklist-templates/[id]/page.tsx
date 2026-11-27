import Link from 'next/link'
import { notFound } from 'next/navigation'
import AdminActionForm from '@/components/admin/AdminActionForm'
import AdminHeader from '@/components/admin/AdminHeader'
import StatusBadge from '@/components/admin/StatusBadge'
import { addChecklistTemplateItemAction, archiveChecklistTemplateAction, duplicateChecklistTemplateAction, removeChecklistTemplateItemAction, updateChecklistTemplateAction, updateChecklistTemplateItemAction } from '@/features/checklist-templates/actions'
import { getChecklistTemplate } from '@/features/checklist-templates/queries'
import type { ChecklistTemplateItem } from '@/features/checklist-templates/types'
import { getActiveDepartmentsForEventAssignments } from '@/features/event-operations/queries'

export default async function ChecklistTemplateDetailPage({ params }: { params: Promise<{ id: string }> }){
  const { id } = await params
  const [template, departments] = await Promise.all([getChecklistTemplate(id), getActiveDepartmentsForEventAssignments()])
  if (!template) notFound()
  return (
    <div className="space-y-6">
      <Link href="/admin/checklist-templates" className="text-sm font-bold text-uiussc-orange">Back to templates</Link>
      <AdminHeader title={template.title} description={`${template.items.length} reusable tasks · ${template.eventType}`} />
      <div className="flex"><StatusBadge status={template.status} /></div>

      <section className="grid gap-5 lg:grid-cols-2">
        <div className="rounded-md border border-slate-200 bg-white p-5">
          <h2 className="text-xl font-extrabold text-uiussc-charcoal">Template information</h2>
          <AdminActionForm action={updateChecklistTemplateAction} id={template.id} submitLabel="Save template" fields={
            <div className="grid gap-3">
              <input name="title" defaultValue={template.title} required className="min-h-10 rounded-md border border-slate-200 px-3 py-2" />
              <textarea name="description" defaultValue={template.description ?? ''} className="min-h-24 rounded-md border border-slate-200 p-3" />
            </div>
          } />
        </div>
        <div className="rounded-md border border-slate-200 bg-white p-5">
          <h2 className="text-xl font-extrabold text-uiussc-charcoal">Duplicate or archive</h2>
          <AdminActionForm action={duplicateChecklistTemplateAction} id={template.id} submitLabel="Duplicate template" fields={
            <div className="grid gap-3">
              <input name="title" required defaultValue={`${template.title} Copy`} className="min-h-10 rounded-md border border-slate-200 px-3 py-2" />
              <input name="eventType" required defaultValue={`${template.eventType}_copy`} className="min-h-10 rounded-md border border-slate-200 px-3 py-2" />
            </div>
          } />
          {template.status === 'active' && <div className="mt-4"><AdminActionForm action={archiveChecklistTemplateAction} id={template.id} submitLabel="Archive template" danger /></div>}
        </div>
      </section>

      <section className="rounded-md border border-slate-200 bg-white p-5">
        <h2 className="text-xl font-extrabold text-uiussc-charcoal">Template tasks</h2>
        <div className="mt-4 grid gap-4">
          {template.items.map((item) => <TemplateTaskEditor key={item.id} item={item} templateId={template.id} departments={departments} />)}
        </div>
      </section>

      {template.status === 'active' && (
        <section className="rounded-md border border-uiussc-orange/30 bg-white p-5">
          <h2 className="text-xl font-extrabold text-uiussc-charcoal">Add task</h2>
          <div className="mt-4"><AdminActionForm action={addChecklistTemplateItemAction} submitLabel="Add template task" fields={<TemplateTaskFields templateId={template.id} departments={departments} />} /></div>
        </section>
      )}
    </div>
  )
}

function TemplateTaskEditor({ item, templateId, departments }: { item: ChecklistTemplateItem; templateId: string; departments: Awaited<ReturnType<typeof getActiveDepartmentsForEventAssignments>> }){
  return (
    <article className="rounded-md border border-slate-200 p-4">
      <p className="mb-3 text-xs font-extrabold text-slate-500">TASK {item.serialNumber}</p>
      <AdminActionForm action={updateChecklistTemplateItemAction} id={item.id} submitLabel="Save task" fields={<TemplateTaskFields templateId={templateId} departments={departments} item={item} />} />
      <div className="mt-3 max-w-xs"><AdminActionForm action={removeChecklistTemplateItemAction} id={item.id} submitLabel="Remove task" danger fields={<input type="hidden" name="templateId" value={templateId} />} /></div>
    </article>
  )
}

function TemplateTaskFields({ templateId, departments, item }: { templateId: string; departments: Awaited<ReturnType<typeof getActiveDepartmentsForEventAssignments>>; item?: ChecklistTemplateItem }){
  return (
    <div className="grid gap-3">
      <input type="hidden" name="templateId" value={templateId} />
      <input name="taskTitle" required defaultValue={item?.taskTitle} placeholder="Task title" className="min-h-10 rounded-md border border-slate-200 px-3 py-2" />
      <textarea name="taskDescription" defaultValue={item?.taskDescription ?? ''} placeholder="Task instructions" className="min-h-20 rounded-md border border-slate-200 p-3" />
      <input type="hidden" name="priority" value={item?.priority ?? 'normal'} />
      <div className="grid gap-3 md:grid-cols-4">
        <select name="departmentId" required defaultValue={item?.departmentId ?? ''} className="min-h-10 rounded-md border border-slate-200 px-3">
          <option value="">Department</option>{departments.map((department) => <option key={department.id} value={department.id}>{department.name}</option>)}
        </select>
        <select name="importanceLevel" defaultValue={item?.importanceLevel ?? 'medium'} className="min-h-10 rounded-md border border-slate-200 px-3" aria-label="Importance level">
          <option value="low">Low</option><option value="medium">Medium</option><option value="high">High</option><option value="critical">Critical</option>
        </select>
        <input name="performanceWeight" type="number" min="1" max="10" defaultValue={item?.performanceWeight ?? 5} className="min-h-10 rounded-md border border-slate-200 px-3" aria-label="Performance weight" />
        <input name="defaultDeadlineDays" type="number" min="0" max="365" defaultValue={item?.defaultDeadlineDays ?? 7} className="min-h-10 rounded-md border border-slate-200 px-3" aria-label="Days before event" />
      </div>
      <p className="text-xs text-slate-500">Suggested weights: Critical 10 · High 7 · Medium 5 · Low 2.</p>
      <select name="isRequired" defaultValue={item?.isRequired === false ? 'no' : 'yes'} className="min-h-10 rounded-md border border-slate-200 px-3">
        <option value="yes">Required</option><option value="no">Optional</option>
      </select>
    </div>
  )
}
