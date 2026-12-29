// Copyright (c) 2026 /vg/station coders
// SPDX-License-Identifier: MIT

import { useState } from 'react';
import {
  Box,
  Button,
  LabeledList,
  NoticeBox,
  Section,
  Stack,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Flag = number | boolean;

type ZoneOption = {
  id: string;
  name: string;
};

type SurgeonInfo = {
  name: string;
  status: string;
  phase: string;
  health_pct: number;
  charge: number | null;
  location: string;
};

type PatientInfo = {
  ref: string;
  name: string;
  location: string;
  on_table: Flag;
  anesthetized: Flag;
  health: number;
  issues: string[];
  eligible_zones: ZoneOption[];
  stump_zones: ZoneOption[];
  attach_limb_zones: ZoneOption[];
  organ_zones: ZoneOption[];
  implant_zones: ZoneOption[];
  amputate_zones: ZoneOption[];
};

type StockInfo = {
  name: string;
  count: number;
  source: string;
  in_freezer: Flag;
};

type OperationInfo = {
  id: string;
  name: string;
  desc: string;
  needs_zone: Flag;
  destructive: Flag;
};

type OrderInfo = {
  id: number;
  patient_name: string;
  op_id: string;
  op_name: string;
  zone: string | null;
  status: string;
  status_detail: string | null;
  ordered_by: string | null;
  surgeon_name: string | null;
  auto_sedate: Flag;
  can_cancel: Flag;
};

type Data = {
  can_control: Flag;
  last_notice: string | null;
  last_notice_is_error: Flag;
  med_surgeon_handoff: Flag;
  med_referral_auto_sedate: Flag;
  surgeons: SurgeonInfo[];
  patients: PatientInfo[];
  operations: OperationInfo[];
  orders: OrderInfo[];
  stock: StockInfo[];
};

const ORDER_STATUS_COLOR: Record<string, string> = {
  queued: 'label',
  waiting: 'average',
  in_progress: 'good',
  done: 'good',
  failed: 'bad',
  canceled: 'bad',
};

const zonesForOp = (
  patient: PatientInfo | undefined,
  opId: string,
): ZoneOption[] => {
  if (!patient) return [];
  if (opId === 'prep_stump') return patient.stump_zones;
  if (opId === 'attach_limb') return patient.attach_limb_zones;
  if (opId === 'replace_organ') return patient.organ_zones;
  if (opId === 'remove_implant') return patient.implant_zones;
  if (opId === 'amputate') return patient.amputate_zones;
  return patient.eligible_zones;
};

export const NpcSurgeryConsole = () => {
  const { act, data } = useBackend<Data>();
  const {
    can_control,
    last_notice,
    last_notice_is_error,
    med_surgeon_handoff = 1,
    med_referral_auto_sedate = 1,
    surgeons = [],
    patients = [],
    operations = [],
    orders = [],
    stock = [],
  } = data;

  const canControl = Boolean(can_control);
  const [selectedPatient, setSelectedPatient] = useState<string>('');
  const [selectedOp, setSelectedOp] = useState<string>('trauma');
  const [selectedZone, setSelectedZone] = useState<string>('');
  const [autoSedate, setAutoSedate] = useState<boolean>(false);

  const patient = patients.find((p) => p.ref === selectedPatient);
  const op = operations.find((o) => o.id === selectedOp);
  const zones = zonesForOp(patient, selectedOp);
  const needsZone = Boolean(op?.needs_zone);
  const canQueue =
    canControl &&
    Boolean(patient) &&
    Boolean(op) &&
    (!needsZone || Boolean(selectedZone));

  return (
    <Window width={760} height={620} title="Surgical Order Console">
      <Window.Content scrollable>
        <Stack vertical fill>
          {last_notice && (
            <Stack.Item>
              <NoticeBox danger={Boolean(last_notice_is_error)}>
                <Stack align="center">
                  <Stack.Item grow>{last_notice}</Stack.Item>
                  {canControl && (
                    <Stack.Item>
                      <Button
                        icon="times"
                        compact
                        onClick={() => act('dismiss_notice')}
                      >
                        Dismiss
                      </Button>
                    </Stack.Item>
                  )}
                </Stack>
              </NoticeBox>
            </Stack.Item>
          )}

          <Stack.Item>
            <Section
              title={`Surgeon Automatons (${surgeons.length})`}
              buttons={
                <>
                  <Button.Checkbox
                    checked={Boolean(med_surgeon_handoff)}
                    disabled={!canControl}
                    tooltip="Medic refers patients needing surgery to active Surgeon units and falls back to self-surgery if none are active."
                    onClick={() =>
                      act('med_toggle_surgeon_handoff', {
                        enabled: !med_surgeon_handoff,
                      })
                    }
                  >
                    Medic Auto-Referral
                  </Button.Checkbox>
                  <Button.Checkbox
                    checked={Boolean(med_referral_auto_sedate)}
                    disabled={!canControl || !med_surgeon_handoff}
                    tooltip="Automatically sedate patients referred by a Medic via Sleeper before surgery."
                    onClick={() =>
                      act('med_toggle_referral_sedate', {
                        enabled: !med_referral_auto_sedate,
                      })
                    }
                  >
                    Auto-Sedate Referrals
                  </Button.Checkbox>
                </>
              }
            >
              {surgeons.length === 0 ? (
                <NoticeBox>
                  No Surgeon Automaton is currently deployed on this level.
                </NoticeBox>
              ) : (
                <LabeledList>
                  {surgeons.map((s) => (
                    <LabeledList.Item key={s.name} label={s.name}>
                      {s.status} ({s.phase}) | {s.health_pct}% HP |{' '}
                      {s.charge === null ? 'No Cell' : `${s.charge}% Cell`} |{' '}
                      {s.location}
                    </LabeledList.Item>
                  ))}
                </LabeledList>
              )}
              <Box color="label" fontSize="12px" mt={1}>
                Medbay Replacement Stock:{' '}
                {stock.length === 0
                  ? 'none found'
                  : stock
                      .map((item) => `${item.name} x${item.count} (${item.source})`)
                      .join(', ')}
              </Box>
            </Section>
          </Stack.Item>

          <Stack.Item>
            <Section title="Schedule Operation">
              <Stack vertical>
                <Stack.Item>
                  <Box bold mb={0.5}>
                    1. Patient (Medbay)
                  </Box>
                  {patients.length === 0 ? (
                    <Box color="label">No living patients in Medbay.</Box>
                  ) : (
                    <Stack wrap>
                      {patients.map((p) => (
                        <Stack.Item key={p.ref}>
                          <Button
                            selected={selectedPatient === p.ref}
                            onClick={() => {
                              setSelectedPatient(p.ref);
                              setSelectedZone('');
                            }}
                          >
                            {p.name} ({p.anesthetized ? 'Sedated' : 'Awake'}
                            {p.on_table ? ', On Table' : ''}
                            {p.issues.length ? ` | ${p.issues.join(', ')}` : ''}
                            )
                          </Button>
                        </Stack.Item>
                      ))}
                    </Stack>
                  )}
                </Stack.Item>

                <Stack.Item>
                  <Box bold mb={0.5}>
                    2. Procedure
                  </Box>
                  <Stack wrap>
                    {operations.map((o) => (
                      <Stack.Item key={o.id}>
                        <Button
                          selected={selectedOp === o.id}
                          color={o.destructive ? 'bad' : undefined}
                          tooltip={o.desc}
                          onClick={() => {
                            setSelectedOp(o.id);
                            setSelectedZone('');
                          }}
                        >
                          {o.name}
                        </Button>
                      </Stack.Item>
                    ))}
                  </Stack>
                  {op && (
                    <Box
                      color={op.destructive ? 'bad' : 'label'}
                      fontSize="12px"
                      mt={0.5}
                    >
                      {op.desc}
                      {op.destructive
                        ? ' Warning: this operation is permanent.'
                        : ''}
                    </Box>
                  )}
                </Stack.Item>

                {needsZone && (
                  <Stack.Item>
                    <Box bold mb={0.5}>
                      {selectedOp === 'replace_organ'
                        ? '3. Target Organ'
                        : '3. Target Limb'}
                    </Box>
                    {!patient ? (
                      <Box color="label">Select a patient first.</Box>
                    ) : zones.length === 0 ? (
                      <Box color="label">
                        {selectedOp === 'replace_organ'
                          ? `No eligible organs on ${patient.name} for this procedure.`
                          : `No eligible limbs on ${patient.name} for this procedure.`}
                      </Box>
                    ) : (
                      <Stack wrap>
                        {zones.map((z) => (
                          <Stack.Item key={z.id}>
                            <Button
                              selected={selectedZone === z.id}
                              onClick={() => setSelectedZone(z.id)}
                            >
                              {z.name}
                            </Button>
                          </Stack.Item>
                        ))}
                      </Stack>
                    )}
                  </Stack.Item>
                )}

                <Stack.Item>
                  <Stack align="center" wrap>
                    <Stack.Item>
                      <Button
                        icon="plus"
                        color={op?.destructive ? 'bad' : 'good'}
                        disabled={!canQueue}
                        onClick={() =>
                          act('queue_order', {
                            patient_ref: selectedPatient,
                            op_id: selectedOp,
                            zone: needsZone ? selectedZone : null,
                            auto_sedate: autoSedate,
                          })
                        }
                      >
                        Queue Operation
                      </Button>
                    </Stack.Item>
                    <Stack.Item>
                      <Button.Checkbox
                        checked={autoSedate}
                        disabled={!canControl}
                        onClick={() => setAutoSedate(!autoSedate)}
                      >
                        Auto-sedate via Sleeper if awake
                      </Button.Checkbox>
                    </Stack.Item>
                  </Stack>
                </Stack.Item>
              </Stack>
            </Section>
          </Stack.Item>

          <Stack.Item grow>
            <Section title={`Surgical Queue (${orders.length})`}>
              {orders.length === 0 ? (
                <Box color="label">No surgical orders queued.</Box>
              ) : (
                <LabeledList>
                  {orders.map((order) => (
                    <LabeledList.Item
                      key={order.id}
                      label={`#${order.id} ${order.patient_name}`}
                      buttons={
                        Boolean(order.can_cancel) &&
                        canControl && (
                          <Button
                            icon="ban"
                            color="bad"
                            onClick={() =>
                              act('cancel_order', { order_id: order.id })
                            }
                          >
                            Cancel
                          </Button>
                        )
                      }
                    >
                      <Box as="span" bold>
                        {order.op_name}
                        {order.zone ? ` (${order.zone})` : ''}
                      </Box>{' '}
                      —{' '}
                      <Box
                        as="span"
                        color={ORDER_STATUS_COLOR[order.status] || 'label'}
                      >
                        {order.status}
                      </Box>
                      {order.status_detail ? ` (${order.status_detail})` : ''}
                      {order.auto_sedate ? ' · Auto-sedate' : ''}
                      {order.surgeon_name ? ` [${order.surgeon_name}]` : ''}
                    </LabeledList.Item>
                  ))}
                </LabeledList>
              )}
            </Section>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};
