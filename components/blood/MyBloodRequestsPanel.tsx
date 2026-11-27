import BloodActionForm from '@/components/blood/BloodActionForm'
import { closeBloodRequestAction, updateMyBloodRequestAction } from '@/features/blood/actions'
import { bloodGroups } from '@/features/blood/constants'
import type { MyBloodRequest } from '@/features/blood/queries'
import { formatBloodPriority, formatBloodRequestStatus, priorityBadgeClass } from '@/features/blood/labels'
import { formatDisplayDate } from '@/lib/date'

type MyBloodRequestsPanelProps = {
  requests: MyBloodRequest[]
}

const editableStatuses = new Set(['submitted', 'under_review', 'approved', 'matching'])
const openStatuses = new Set(['submitted', 'under_review', 'approved', 'matching', 'partially_fulfilled'])
const urgencyOptions = ['normal', 'urgent', 'critical'] as const

export default function MyBloodRequestsPanel({ requests }: MyBloodRequestsPanelProps){
  return (
    <section className="rounded-md border border-slate-200 bg-white p-6 shadow-xl shadow-slate-900/5">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <p className="text-xs font-bold uppercase tracking-[0.18em] text-uiussc-green">My Requests</p>
          <h2 className="mt-2 text-2xl font-extrabold text-uiussc-navy">Track blood support requests</h2>
        </div>
        <span className="rounded-full bg-slate-100 px-3 py-1 text-xs font-bold text-slate-700">{requests.length} total</span>
      </div>

      <div className="mt-5 grid gap-4">
        {requests.map((request) => (
          <article key={request.blood_request_id} className="rounded-md border border-slate-200 p-4">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div>
                <h3 className="font-extrabold text-uiussc-charcoal">{request.public_reference_code}</h3>
                <p className="mt-1 text-sm text-slate-600">{request.blood_group} - {request.quantity} unit(s) - {request.location || 'Location not set'}</p>
                <p className="mt-1 text-xs font-bold text-slate-500">Submitted {formatDisplayDate(request.created_at)}</p>
              </div>
              <div className="flex flex-wrap gap-2">
                <span className={`rounded-full px-3 py-1 text-xs font-bold ring-1 ${priorityBadgeClass(request.urgency)}`}>{formatBloodPriority(request.urgency)}</span>
                <span className="rounded-full bg-slate-100 px-3 py-1 text-xs font-bold text-slate-700">{formatBloodRequestStatus(request.request_status)}</span>
              </div>
            </div>

            <div className="mt-3 grid gap-2 text-sm text-slate-600 sm:grid-cols-2 lg:grid-cols-4">
              <p>Fulfilled: <span className="font-bold text-uiussc-charcoal">{request.units_fulfilled}/{request.quantity}</span></p>
              <p>Donors assigned: <span className="font-bold text-uiussc-charcoal">{request.assigned_donor_count}</span></p>
              <p>Batch runs: <span className="font-bold text-uiussc-charcoal">{request.active_batch_count}</span></p>
              <p>Last update: <span className="font-bold text-uiussc-charcoal">{formatDisplayDate(request.updated_at)}</span></p>
            </div>

            {request.notes && <p className="mt-3 rounded-md bg-slate-50 p-3 text-sm text-slate-600">{request.notes}</p>}

            <details className="mt-4 rounded-md border border-slate-200 bg-slate-50 p-4">
              <summary className="cursor-pointer text-sm font-extrabold text-uiussc-charcoal">History and request controls</summary>
              <div className="mt-4 grid gap-4">
                <div>
                  <h4 className="text-sm font-extrabold text-uiussc-charcoal">Status History</h4>
                  <div className="mt-2 grid gap-2">
                    {request.history.length === 0 ? (
                      <p className="text-sm text-slate-600">No status updates yet.</p>
                    ) : request.history.map((item) => (
                      <div key={`${item.status}-${item.changedAt}`} className="rounded-md bg-white p-3 text-sm text-slate-600 ring-1 ring-slate-200">
                        <p className="font-bold text-uiussc-charcoal">{formatBloodRequestStatus(item.status)}</p>
                        <p className="text-xs font-semibold text-slate-500">{formatDisplayDate(item.changedAt)}</p>
                        {item.reason && <p className="mt-1">{item.reason}</p>}
                      </div>
                    ))}
                  </div>
                </div>

                {editableStatuses.has(request.request_status) && (
                  <div className="rounded-md bg-white p-4 ring-1 ring-slate-200">
                    <h4 className="text-sm font-extrabold text-uiussc-charcoal">Update Request</h4>
                    <div className="mt-3">
                      <BloodActionForm action={updateMyBloodRequestAction} submitLabel="Save Changes">
                        <input type="hidden" name="requestId" value={request.blood_request_id} />
                        <div className="grid gap-3 sm:grid-cols-2">
                          <label className="grid gap-1 text-sm font-bold text-slate-700">
                            Blood Group
                            <select name="bloodGroup" defaultValue={request.blood_group} className="field text-sm">
                              {bloodGroups.map((group) => <option key={group} value={group}>{group}</option>)}
                            </select>
                          </label>
                          <label className="grid gap-1 text-sm font-bold text-slate-700">
                            Units
                            <input name="quantity" type="number" min="1" max="8" defaultValue={request.quantity} className="field text-sm" />
                          </label>
                          <label className="grid gap-1 text-sm font-bold text-slate-700">
                            Urgency
                            <select name="urgency" defaultValue={request.urgency === 'emergency' ? 'critical' : request.urgency} className="field text-sm">
                              {urgencyOptions.map((urgency) => <option key={urgency} value={urgency}>{formatBloodPriority(urgency)}</option>)}
                            </select>
                          </label>
                          <label className="grid gap-1 text-sm font-bold text-slate-700">
                            Location
                            <input name="location" defaultValue={request.location} className="field text-sm" />
                          </label>
                        </div>
                        <label className="grid gap-1 text-sm font-bold text-slate-700">
                          Notes
                          <input name="notes" defaultValue={request.notes ?? ''} className="field text-sm" />
                        </label>
                      </BloodActionForm>
                    </div>
                  </div>
                )}

                {openStatuses.has(request.request_status) && (
                  <div className="rounded-md bg-white p-4 ring-1 ring-slate-200">
                    <h4 className="text-sm font-extrabold text-uiussc-charcoal">Close Request</h4>
                    <div className="mt-3">
                      <BloodActionForm action={closeBloodRequestAction} submitLabel="Close Request">
                        <input type="hidden" name="requestId" value={request.blood_request_id} />
                        <input name="reason" className="field text-sm" placeholder="Reason for closing" />
                      </BloodActionForm>
                    </div>
                  </div>
                )}
              </div>
            </details>
          </article>
        ))}
        {requests.length === 0 && <p className="rounded-md bg-slate-50 p-4 text-sm text-slate-600">You have not submitted any blood support requests yet.</p>}
      </div>
    </section>
  )
}
