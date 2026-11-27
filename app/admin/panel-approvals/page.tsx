import AccessDenied from '@/components/admin/AccessDenied'
import AdminActionForm from '@/components/admin/AdminActionForm'
import AdminHeader from '@/components/admin/AdminHeader'
import EmptyAdminState from '@/components/admin/EmptyAdminState'
import StatusBadge from '@/components/admin/StatusBadge'
import { getAdminContext } from '@/features/admin/queries/getAdminContext'
import { reviewPanelApprovalAction } from '@/features/panel-approvals/actions'
import { getPendingPanelApprovals } from '@/features/panel-approvals/queries'
import { formatDisplayDate } from '@/lib/date'

export default async function PanelApprovalsPage(){
  const context = await getAdminContext()

  if(!context.permissions.canReviewPanelApprovals){
    return <AccessDenied />
  }

  const requests = await getPendingPanelApprovals()

  return (
    <div>
      <AdminHeader
        title="Panel Member approvals"
        description="Review verified requests for official UIUSSC positions and their authorized department scope."
      />

      {requests.length === 0 ? <EmptyAdminState message="No verified Panel Member requests are waiting for approval." /> : (
        <div className="grid gap-4">
          {requests.map((request) => (
            <article key={request.applicationId} className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
              <div className="flex flex-wrap items-start justify-between gap-4">
                <div>
                  <h2 className="text-xl font-extrabold text-uiussc-charcoal">{request.applicantName}</h2>
                  <p className="mt-1 break-all text-sm text-slate-600">{request.officialEmail}</p>
                </div>
                <div className="flex flex-wrap gap-2">
                  <StatusBadge status={request.requestStatus} />
                  <StatusBadge status={request.verificationStatus} />
                </div>
              </div>

              <dl className="mt-5 grid gap-4 text-sm sm:grid-cols-2 lg:grid-cols-4">
                <Info label="Student ID" value={request.studentId} />
                <Info label="Requested position" value={request.requestedPositionName} />
                <Info label="Department" value={request.requestedDepartmentName ?? 'Club-wide'} />
                <Info label="Request date" value={formatDisplayDate(request.requestedAt)} />
              </dl>

              <div className="mt-5 grid gap-4 border-t border-slate-200 pt-5 lg:grid-cols-2">
                <AdminActionForm
                  action={reviewPanelApprovalAction}
                  id={request.applicationId}
                  submitLabel="Approve"
                  fields={
                    <>
                      <input type="hidden" name="decision" value="approved" />
                      <label className="grid gap-2 text-sm font-bold text-slate-700">
                        Approval note
                        <textarea name="reason" className="min-h-20 rounded-md border border-slate-200 p-3 font-normal" placeholder="Optional internal reason" />
                      </label>
                    </>
                  }
                />
                <AdminActionForm
                  action={reviewPanelApprovalAction}
                  id={request.applicationId}
                  submitLabel="Reject"
                  danger
                  fields={
                    <>
                      <input type="hidden" name="decision" value="rejected" />
                      <label className="grid gap-2 text-sm font-bold text-slate-700">
                        Rejection reason
                        <textarea name="reason" required className="min-h-20 rounded-md border border-slate-200 p-3 font-normal" />
                      </label>
                    </>
                  }
                />
              </div>
            </article>
          ))}
        </div>
      )}
    </div>
  )
}

function Info({ label, value }: { label: string; value: string }){
  return (
    <div>
      <dt className="font-bold text-slate-500">{label}</dt>
      <dd className="mt-1 break-words font-semibold text-slate-800">{value}</dd>
    </div>
  )
}
