// Copyright (c) 2026 /vg/station coders
// SPDX-License-Identifier: MIT

import {
  Box,
  Button,
  Divider,
  Flex,
  LabeledList,
  NoticeBox,
  NumberInput,
  ProgressBar,
  Section,
  Stack,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Flag = number | boolean;

type JobOption = {
  id: string;
  name: string;
  desc: string;
  required_module: string | null;
};

type DepartmentNeed = {
  job: string;
  count: number;
};

type HaulerGeneralTarget = {
  id: string;
  label: string;
  enabled: Flag;
};

type HaulerPlasmaQuota = {
  id: string;
  label: string;
  limit: number;
  unlimited: Flag;
  delivered: number;
};

type NpcUnit = {
  ref: string;
  name: string;
  module: string;
  modtype: string | null;
  status: string;
  halt_reason: string | null;
  job_id: string;
  job_name: string;
  phase: string;
  goal: string | null;
  last_error: string | null;
  location: string;
  in_dock: Flag;
  health: number;
  max_health: number;
  health_pct: number;
  brute: number;
  burn: number;
  damaged_components: string[];
  charge: number | null;
  locked_down: Flag;
  emagged: Flag;
  has_dock: Flag;
  paused: Flag;
  hold_fire: Flag;
  halted: Flag;
  can_resume: Flag;
  borgimage: string;
};

type Data = {
  can_control: Flag;
  last_notice: string | null;
  last_notice_is_error: Flag;
  jobs: JobOption[];
  department_needs: DepartmentNeed[];
  hauler_general_targets: HaulerGeneralTarget[];
  hauler_plasma_quotas: HaulerPlasmaQuota[];
  hauler_plasma_max_limit: number;
  units: NpcUnit[];
};

const STATUS_DISPLAY: Record<string, { label: string; color: string }> = {
  active: { label: 'Active', color: 'good' },
  idle: { label: 'Idle', color: 'label' },
  paused: { label: 'Paused', color: 'average' },
  recharging: { label: 'Recharging', color: 'average' },
  recalling: { label: 'Recalling to Dock', color: 'average' },
  retreating: { label: 'Retreating', color: 'bad' },
  disabled: { label: 'Disabled / Needs Repair', color: 'bad' },
  locked: { label: 'Locked Down', color: 'average' },
  halted: { label: 'Halted', color: 'bad' },
  dead: { label: 'Destroyed', color: 'bad' },
};

const JobAssignmentButtons = (props: {
  unit: NpcUnit;
  jobs: JobOption[];
  canControl: boolean;
}) => {
  const { act } = useBackend<Data>();
  const { unit, jobs, canControl } = props;
  const blocked =
    !canControl || unit.status === 'dead' || Boolean(unit.emagged);

  return (
    <Stack wrap>
      <Stack.Item>
        <Button
          icon="ban"
          selected={unit.job_id === 'idle'}
          disabled={blocked}
          tooltip="Clear current assignment and put the unit in idle standby."
          onClick={() =>
            act('assign_job', {
              ref: unit.ref,
              job_id: 'idle',
            })
          }
        >
          Idle
        </Button>
      </Stack.Item>
      {jobs.map((job) => {
        const mismatch = Boolean(
          unit.modtype &&
            job.required_module &&
            unit.modtype !== job.required_module,
        );
        return (
          <Stack.Item key={job.id}>
            <Button
              selected={unit.job_id === job.id}
              disabled={blocked || mismatch}
              tooltip={
                mismatch
                  ? `Requires ${job.required_module} module (installed: ${unit.modtype}).`
                  : job.desc
              }
              onClick={() =>
                act('assign_job', {
                  ref: unit.ref,
                  job_id: job.id,
                })
              }
            >
              {job.name}
            </Button>
          </Stack.Item>
        );
      })}
    </Stack>
  );
};

const UnitCard = (props: {
  unit: NpcUnit;
  jobs: JobOption[];
  canControl: boolean;
}) => {
  const { act } = useBackend<Data>();
  const { unit, jobs, canControl } = props;
  const statusInfo = STATUS_DISPLAY[unit.status] || {
    label: unit.status,
    color: 'label',
  };
  const maxHealth = unit.max_health > 0 ? unit.max_health : 1;

  return (
    <Section
      title={unit.name}
      buttons={
        <>
          {unit.can_resume ? (
            <Button
              icon="play"
              color="good"
              disabled={!canControl}
              onClick={() =>
                act('resume', {
                  ref: unit.ref,
                })
              }
            >
              Resume
            </Button>
          ) : (
            <Button
              icon="pause"
              disabled={
                !canControl ||
                Boolean(unit.paused) ||
                Boolean(unit.halted) ||
                unit.status === 'dead'
              }
              onClick={() =>
                act('pause', {
                  ref: unit.ref,
                })
              }
            >
              Pause
            </Button>
          )}
          <Button
            icon="home"
            disabled={
              !canControl ||
              !unit.has_dock ||
              Boolean(unit.in_dock) ||
              unit.status === 'recalling' ||
              unit.status === 'dead'
            }
            onClick={() =>
              act('recall', {
                ref: unit.ref,
              })
            }
          >
            Recall to Dock
          </Button>
          <Button
            icon="ban"
            selected={Boolean(unit.hold_fire)}
            disabled={!canControl || unit.status === 'dead'}
            tooltip="The unit never fires or attacks, and only retreats."
            onClick={() =>
              act('hold_fire', {
                ref: unit.ref,
                hold_fire: !unit.hold_fire,
              })
            }
          >
            Hold Fire
          </Button>
        </>
      }
    >
      <Flex>
        <Flex.Item>
          <img
            src={`data:image/png;base64,${unit.borgimage}`}
            height="64px"
            width="64px"
            style={{
              imageRendering: 'pixelated',
            }}
          />
        </Flex.Item>
        <Flex.Item>
          <Divider vertical />
        </Flex.Item>
        <Flex.Item grow>
          <LabeledList>
            <LabeledList.Item label="Status">
              <Box color={statusInfo.color} bold>
                {statusInfo.label}
                {unit.halt_reason ? ` (${unit.halt_reason})` : ''}
              </Box>
            </LabeledList.Item>
            <LabeledList.Item label="Location">
              {unit.location}
              {unit.in_dock ? ' (Docked)' : ''}
            </LabeledList.Item>
            <LabeledList.Item label="Health">
              <ProgressBar
                value={Math.max(unit.health, 0)}
                minValue={0}
                maxValue={maxHealth}
                ranges={{
                  good: [maxHealth * 0.7, Infinity],
                  average: [maxHealth * 0.35, maxHealth * 0.7],
                  bad: [-Infinity, maxHealth * 0.35],
                }}
              >
                {unit.health} / {unit.max_health} ({unit.health_pct}%)
              </ProgressBar>
              {unit.brute > 0 || unit.burn > 0 ? (
                <Box color="bad" mt={0.5}>
                  Brute: {unit.brute} | Burn: {unit.burn}
                </Box>
              ) : null}
            </LabeledList.Item>
            {unit.damaged_components && unit.damaged_components.length > 0 ? (
              <LabeledList.Item label="Damaged Parts">
                <Box color="bad">{unit.damaged_components.join(', ')}</Box>
              </LabeledList.Item>
            ) : null}
            <LabeledList.Item label="Cell Charge">
              {typeof unit.charge === 'number' ? (
                <ProgressBar
                  value={unit.charge}
                  minValue={0}
                  maxValue={100}
                  ranges={{
                    good: [70, Infinity],
                    average: [30, 70],
                    bad: [-Infinity, 30],
                  }}
                >
                  {unit.charge}%
                </ProgressBar>
              ) : (
                <Box color="bad">No Cell</Box>
              )}
            </LabeledList.Item>
            <LabeledList.Item label="Module">{unit.module}</LabeledList.Item>
            <LabeledList.Item label="Job / Phase">
              {unit.job_name} ({unit.phase})
            </LabeledList.Item>
            {unit.goal ? (
              <LabeledList.Item label="Goal">{unit.goal}</LabeledList.Item>
            ) : null}
            {unit.last_error ? (
              <LabeledList.Item label="Last Error">
                <Box color="average">{unit.last_error}</Box>
              </LabeledList.Item>
            ) : null}
            <LabeledList.Item label="Assign Job">
              <JobAssignmentButtons
                unit={unit}
                jobs={jobs}
                canControl={canControl}
              />
            </LabeledList.Item>
          </LabeledList>
        </Flex.Item>
      </Flex>
    </Section>
  );
};

export const NpcUnitConsole = () => {
  const { act, data } = useBackend<Data>();
  const {
    can_control,
    last_notice,
    last_notice_is_error,
    jobs = [],
    department_needs = [],
    hauler_general_targets = [],
    hauler_plasma_quotas = [],
    hauler_plasma_max_limit = 500,
    units = [],
  } = data;
  const canControl = Boolean(can_control);

  return (
    <Window width={620} height={540}>
      <Window.Content scrollable>
        {!canControl ? (
          <NoticeBox>
            Read-only telemetry — Robotics or Research Director access required
            to manage units.
          </NoticeBox>
        ) : null}

        {last_notice ? (
          <NoticeBox danger={Boolean(last_notice_is_error)}>
            <Flex align="center" justify="space-between">
              <Flex.Item>{last_notice}</Flex.Item>
              {canControl ? (
                <Flex.Item>
                  <Button
                    icon="times"
                    tooltip="Dismiss notice"
                    onClick={() => act('dismiss_notice')}
                  />
                </Flex.Item>
              ) : null}
            </Flex>
          </NoticeBox>
        ) : null}

        {department_needs.length > 0 ? (
          <Section title="Unfilled Station Jobs">
            <Stack wrap>
              {department_needs.map((need) => (
                <Stack.Item key={need.job}>
                  <Box color="label">
                    {need.job} x{need.count}
                  </Box>
                </Stack.Item>
              ))}
            </Stack>
          </Section>
        ) : null}

        {hauler_general_targets.length > 0 ||
        hauler_plasma_quotas.length > 0 ? (
          <Section
            title="Hauler Delivery Setup"
            buttons={
              <Button
                icon="undo"
                disabled={!canControl}
                tooltip="Reset round-total plasma delivery counters to 0."
                onClick={() => act('hauler_reset_plasma')}
              >
                Reset Counts
              </Button>
            }
          >
            <LabeledList>
              {hauler_general_targets.length > 0 ? (
                <LabeledList.Item label="General Materials">
                  <Stack wrap>
                    {hauler_general_targets.map((target) => (
                      <Stack.Item key={target.id}>
                        <Button.Checkbox
                          checked={Boolean(target.enabled)}
                          disabled={!canControl}
                          onClick={() =>
                            act('hauler_toggle_target', { dept: target.id })
                          }
                        >
                          {target.label}
                        </Button.Checkbox>
                      </Stack.Item>
                    ))}
                  </Stack>
                </LabeledList.Item>
              ) : null}
              {hauler_plasma_quotas.length > 0 ? (
                <LabeledList.Item label="Plasma Quotas">
                  <Box color="label" mb={0.5} fontSize={0.9}>
                    Order: Medical -&gt; Science -&gt; Mechanics -&gt; Cargo
                    overflow
                  </Box>
                  <Stack vertical g={0.5}>
                    {hauler_plasma_quotas.map((q) => (
                      <Stack.Item key={q.id}>
                        <Flex align="center" justify="space-between">
                          <Flex.Item width="160px">
                            <Box bold inline>
                              {q.label}
                            </Box>{' '}
                            <Box color="label" inline>
                              ({q.delivered} /{' '}
                              {q.unlimited ? 'Unlimited' : q.limit})
                            </Box>
                          </Flex.Item>
                          <Flex.Item>
                            <NumberInput
                              minValue={0}
                              maxValue={hauler_plasma_max_limit}
                              step={5}
                              value={q.unlimited ? 0 : q.limit}
                              unit="sheets"
                              disabled={!canControl || Boolean(q.unlimited)}
                              onChange={(value) =>
                                act('hauler_set_plasma_limit', {
                                  dept: q.id,
                                  limit: value,
                                })
                              }
                            />{' '}
                            <Button
                              selected={Boolean(q.unlimited)}
                              disabled={!canControl}
                              onClick={() =>
                                act('hauler_set_plasma_limit', {
                                  dept: q.id,
                                  unlimited: !q.unlimited,
                                })
                              }
                            >
                              Unlimited
                            </Button>
                          </Flex.Item>
                        </Flex>
                      </Stack.Item>
                    ))}
                  </Stack>
                </LabeledList.Item>
              ) : null}
            </LabeledList>
          </Section>
        ) : null}

        {!units.length ? (
          <NoticeBox>No autonomous units detected.</NoticeBox>
        ) : (
          units.map((unit) => (
            <UnitCard
              key={unit.ref}
              unit={unit}
              jobs={jobs}
              canControl={canControl}
            />
          ))
        )}
      </Window.Content>
    </Window>
  );
};
