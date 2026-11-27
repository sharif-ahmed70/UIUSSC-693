'use client'

import { useActionState, useState } from 'react'
import {
  academicDepartments,
  academicPrograms,
  accountTypes,
} from '@/data/registration'
import { registerMemberAction } from '@/features/registration/actions'
import { initialRegistrationState, type RegistrationOption } from '@/features/registration/types'

type RegistrationFormProps = {
  positions: RegistrationOption[]
}

export default function RegistrationForm({ positions }: RegistrationFormProps){
  const [state, action, pending] = useActionState(registerMemberAction, initialRegistrationState)
  const [accountType, setAccountType] = useState<'ui_student' | 'general_member' | 'panel_member'>('ui_student')
  const [requestedPositionId, setRequestedPositionId] = useState('')
  const requestedPosition = positions.find((position) => position.value === requestedPositionId)
  const fieldError = (name: string) => state.fieldErrors?.[name]?.[0]

  if(state.status === 'check_email'){
    return (
      <div className="rounded-md border border-emerald-200 bg-emerald-50 p-6 text-emerald-950" role="status">
        <h2 className="text-xl font-extrabold">Verify your official UIU email</h2>
        <p className="mt-2 leading-7">{state.message}</p>
        <p className="mt-3 text-sm">After opening the email link, you will return here to verify your phone and optionally add a profile picture.</p>
      </div>
    )
  }

  return (
    <form action={action} className="space-y-8 rounded-md border border-slate-200 bg-white p-5 shadow-xl shadow-slate-900/5 sm:p-8" noValidate>
      <div className="sr-only" aria-hidden="true">
        <label htmlFor="website">Website</label>
        <input id="website" name="website" type="text" tabIndex={-1} autoComplete="off" />
      </div>

      {state.message && (
        <div className="rounded-md border border-red-200 bg-red-50 p-4 text-sm font-semibold text-red-800" role="alert">
          {state.message}
        </div>
      )}

      <fieldset disabled={pending} className="space-y-5">
        <legend className="text-xl font-extrabold text-uiussc-charcoal">Account details</legend>
        <div className="grid gap-5 md:grid-cols-2">
          <Field id="fullName" label="Full Name" error={fieldError('fullName')} autoComplete="name" required />
          <Field id="email" label="Official UIU Email" type="email" error={fieldError('email')} autoComplete="email" required />
          <Field id="phone" label="Phone Number" type="tel" placeholder="01XXXXXXXXX" error={fieldError('phone')} autoComplete="tel" required />
          <Field id="studentId" label="Student ID" error={fieldError('studentId')} required />
          <Select id="academicDepartment" label="Department" options={academicDepartments.map(toOption)} error={fieldError('academicDepartment')} required />
          <Select id="program" label="Program" options={academicPrograms.map(toOption)} error={fieldError('program')} required />
          <Field id="batch" label="Batch" placeholder="Example: 231" error={fieldError('batch')} required />
          <div className="hidden md:block" aria-hidden="true" />
          <Field id="password" label="Password" type="password" error={fieldError('password')} autoComplete="new-password" required />
          <Field id="confirmPassword" label="Confirm Password" type="password" error={fieldError('confirmPassword')} autoComplete="new-password" required />
        </div>
      </fieldset>

      <fieldset disabled={pending} className="space-y-4">
        <legend className="text-xl font-extrabold text-uiussc-charcoal">Account classification</legend>
        <p className="text-sm leading-6 text-slate-600">Choose your current relationship with UIUSSC. Club and panel accounts are for existing club members.</p>
        <RadioGroup
          name="registrationType"
          label="Account Type"
          options={accountTypes}
          error={fieldError('registrationType')}
          defaultValue="ui_student"
          onChange={(value) => setAccountType(value as 'ui_student' | 'general_member' | 'panel_member')}
        />
        <input
          type="hidden"
          name="priorMembershipStatus"
          value={accountType === 'ui_student' ? 'not_club_member' : 'existing_club_member'}
        />
      </fieldset>

      {accountType === 'panel_member' && (
        <fieldset disabled={pending} className="space-y-5 rounded-md border border-amber-200 bg-amber-50 p-5">
          <legend className="px-2 text-lg font-extrabold text-amber-950">Panel request</legend>
          <p className="text-sm leading-6 text-amber-900">Panel access remains inactive until an authorized President or Super Admin reviews the verified request.</p>
          <div className="grid gap-5 md:grid-cols-2">
            <Select id="requestedPositionId" label="Requested Position" options={positions} error={fieldError('requestedPositionId')} required onChange={setRequestedPositionId} />
            <div className="space-y-2">
              <p className="text-sm font-bold text-slate-800">Authorized Department</p>
              <div className="field flex items-center bg-white text-slate-700">
                {requestedPosition ? requestedPosition.departmentLabel ?? 'Club-wide / no department' : 'Select a position first'}
              </div>
              <input type="hidden" name="requestedDepartmentId" value={requestedPosition?.departmentId ?? ''} />
              {fieldError('requestedDepartmentId') && <p className="text-sm font-semibold text-red-700">{fieldError('requestedDepartmentId')}</p>}
            </div>
          </div>
        </fieldset>
      )}

      <div className="rounded-md border border-slate-200 bg-slate-50 p-4 text-sm leading-6 text-slate-700">
        Official UIU email and phone verification are required. Club members can add an optional profile picture after email verification.
      </div>

      <label className="flex items-start gap-3 text-sm leading-6 text-slate-700">
        <input name="consent" type="checkbox" required className="mt-1 h-4 w-4 rounded border-slate-300 text-uiussc-orange focus:ring-uiussc-orange" />
        <span>I confirm that this information is accurate and may be used for UIUSSC membership and volunteer coordination.</span>
      </label>
      {fieldError('consent') && <p className="text-sm font-semibold text-red-700">{fieldError('consent')}</p>}

      <button
        type="submit"
        disabled={pending}
        className="min-h-12 rounded-md bg-uiussc-orange px-6 py-3 text-sm font-extrabold text-white shadow-lg shadow-uiussc-orange/20 transition hover:bg-[#e85d00] focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/30 disabled:cursor-not-allowed disabled:opacity-60"
      >
        {pending ? 'Creating account...' : 'Create UIUSSC Account'}
      </button>
    </form>
  )
}

function toOption(value: string){
  return { value, label: value }
}

function Field({ id, label, error, type = 'text', required, ...inputProps }: {
  id: string
  label: string
  error?: string
  type?: string
  required?: boolean
  placeholder?: string
  autoComplete?: string
}){
  return (
    <div className="space-y-2">
      <label htmlFor={id} className="text-sm font-bold text-slate-800">{label}{required && <span className="text-uiussc-orange"> *</span>}</label>
      <input
        id={id}
        name={id}
        type={type}
        required={required}
        aria-invalid={Boolean(error)}
        aria-describedby={error ? `${id}-error` : undefined}
        className="field"
        {...inputProps}
      />
      {error && <p id={`${id}-error`} className="text-sm font-semibold text-red-700">{error}</p>}
    </div>
  )
}

function Select({ id, label, options, error, required, emptyLabel = 'Select one', onChange }: {
  id: string
  label: string
  options: readonly RegistrationOption[]
  error?: string
  required?: boolean
  emptyLabel?: string
  onChange?: (value: string) => void
}){
  return (
    <div className="space-y-2">
      <label htmlFor={id} className="text-sm font-bold text-slate-800">{label}{required && <span className="text-uiussc-orange"> *</span>}</label>
      <select id={id} name={id} required={required} defaultValue="" onChange={(event) => onChange?.(event.target.value)} className="field" aria-invalid={Boolean(error)} aria-describedby={error ? `${id}-error` : undefined}>
        <option value="">{emptyLabel}</option>
        {options.map((option) => <option key={option.value} value={option.value}>{option.label}</option>)}
      </select>
      {error && <p id={`${id}-error`} className="text-sm font-semibold text-red-700">{error}</p>}
    </div>
  )
}

function RadioGroup({ name, label, options, defaultValue, error, onChange }: {
  name: string
  label: string
  options: readonly RegistrationOption[]
  defaultValue: string
  error?: string
  onChange?: (value: string) => void
}){
  return (
    <div className="space-y-3">
      <p className="text-sm font-bold text-slate-800">{label} <span className="text-uiussc-orange">*</span></p>
      <div className="grid gap-3 sm:grid-cols-2">
        {options.map((option) => (
          <label key={option.value} className="flex min-h-12 cursor-pointer items-center gap-3 rounded-md border border-slate-200 bg-white px-4 py-3 text-sm font-semibold text-slate-700 transition hover:border-uiussc-orange focus-within:ring-4 focus-within:ring-uiussc-orange/15">
            <input type="radio" name={name} value={option.value} defaultChecked={option.value === defaultValue} onChange={() => onChange?.(option.value)} required />
            <span>{option.label}</span>
          </label>
        ))}
      </div>
      {error && <p className="text-sm font-semibold text-red-700">{error}</p>}
    </div>
  )
}
