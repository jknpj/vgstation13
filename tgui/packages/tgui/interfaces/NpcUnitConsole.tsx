// Copyright (c) 2026 /vg/station coders
// SPDX-License-Identifier: MIT

import { useState } from 'react';
import {
  Box,
  Button,
  Collapsible,
  Divider,
  Dropdown,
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

type HaulerOption = {
  id: string;
  label: string;
};

type HaulerRule = {
  id: number;
  material_id: string;
  material_label: string;
  location_id: string;
  location_label: string;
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
  hauler_materials: HaulerOption[];
  hauler_locations: HaulerOption[];
  hauler_rules: HaulerRule[];
  hauler_limit_max: number;
  hauler_max_rules: number;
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
    hauler_materials = [],
    hauler_locations = [],
    hauler_rules = [],
    hauler_limit_max = 500,
    hauler_max_rules = 20,
    units = [],
  } = data;
  const canControl = Boolean(can_control);
  const [newMatId, setNewMatId] = useState('*');
  const [newLocId, setNewLocId] = useState('@science');
  const [newLimit, setNewLimit] = useState(20);
  const [newUnlimited, setNewUnlimited] = useState(false);

  const matOptions = hauler_materials.map((m) => m.label);
  const locOptions = hauler_locations.map((l) => l.label);
  const selectedMat =
    hauler_materials.find((m) => m.id === newMatId) || hauler_materials[0];
  const selectedLoc =
    hauler_locations.find((l) => l.id === newLocId) || hauler_locations[0];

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
          <Section title="Unfilled Automaton Roles">
            <Stack wrap>
              {department_needs.map((need) => (
                <Stack.Item key={need.job}>
                  <Box
                    inline
                    backgroundColor="rgba(255, 255, 255, 0.06)"
                    px={0.8}
                    py={0.3}
                  >
                    {need.job}{' '}
                    <Box inline bold color="good">
                      {need.count} open
                    </Box>
                  </Box>
                </Stack.Item>
              ))}
            </Stack>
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

        {hauler_materials.length > 0 && hauler_locations.length > 0 ? (
          <Collapsible
            title="Hauler Delivery Rules"
            buttons={
              <>
                <Button
                  icon="undo"
                  disabled={!canControl}
                  tooltip="Reset all rule delivery counters to 0."
                  onClick={() => act('hauler_reset_counts')}
                >
                  Reset Counts
                </Button>
                <Button
                  icon="sync"
                  disabled={!canControl}
                  tooltip="Restore the default delivery rules."
                  onClick={() => act('hauler_reset_defaults')}
                >
                  Reset Defaults
                </Button>
              </>
            }
          >
            <Box color="label" mb={0.5} fontSize={0.9}>
              Finite limits run top-to-bottom per material; Unlimited rules
              rotate; overflow goes to Cargo.
            </Box>
            {hauler_rules.length === 0 ? (
              <Box color="label" mb={1}>
                No delivery rules configured (all materials go to Cargo).
              </Box>
            ) : (
              <Stack vertical g={0.5} mb={1}>
                {hauler_rules.map((rule, idx) => (
                  <Stack.Item key={rule.id}>
                    <Flex align="center" justify="space-between">
                      <Flex.Item grow>
                        <Button
                          icon="arrow-up"
                          disabled={!canControl || idx === 0}
                          onClick={() =>
                            act('hauler_move_rule', {
                              rule_id: rule.id,
                              dir: 'up',
                            })
                          }
                        />
                        <Button
                          icon="arrow-down"
                          disabled={
                            !canControl || idx === hauler_rules.length - 1
                          }
                          onClick={() =>
                            act('hauler_move_rule', {
                              rule_id: rule.id,
                              dir: 'down',
                            })
                          }
                        />{' '}
                        <Box bold inline>
                          {rule.material_label}
                        </Box>{' '}
                        -&gt; {rule.location_label}{' '}
                        <Box color="label" inline>
                          ({rule.delivered} /{' '}
                          {rule.unlimited ? 'Unlimited' : rule.limit})
                        </Box>
                      </Flex.Item>
                      <Flex.Item>
                        <NumberInput
                          minValue={0}
                          maxValue={hauler_limit_max}
                          step={5}
                          value={rule.unlimited ? 0 : rule.limit}
                          unit="sheets"
                          disabled={!canControl || Boolean(rule.unlimited)}
                          onChange={(value) =>
                            act('hauler_set_rule_limit', {
                              rule_id: rule.id,
                              limit: value,
                            })
                          }
                        />{' '}
                        <Button
                          selected={Boolean(rule.unlimited)}
                          disabled={!canControl}
                          onClick={() =>
                            act('hauler_set_rule_limit', {
                              rule_id: rule.id,
                              unlimited: !rule.unlimited,
                            })
                          }
                        >
                          Unlimited
                        </Button>{' '}
                        <Button
                          icon="times"
                          color="bad"
                          disabled={!canControl}
                          tooltip="Remove rule"
                          onClick={() =>
                            act('hauler_remove_rule', { rule_id: rule.id })
                          }
                        />
                      </Flex.Item>
                    </Flex>
                  </Stack.Item>
                ))}
              </Stack>
            )}
            {canControl ? (
              <>
                <Divider />
                <Flex align="center" wrap g={0.5}>
                  <Flex.Item>
                    <Dropdown
                      width="150px"
                      options={matOptions}
                      selected={selectedMat ? selectedMat.label : ''}
                      onSelected={(label) => {
                        const match = hauler_materials.find(
                          (m) => m.label === label,
                        );
                        if (match) {
                          setNewMatId(match.id);
                        }
                      }}
                    />
                  </Flex.Item>
                  <Flex.Item>-&gt;</Flex.Item>
                  <Flex.Item>
                    <Dropdown
                      width="160px"
                      options={locOptions}
                      selected={selectedLoc ? selectedLoc.label : ''}
                      onSelected={(label) => {
                        const match = hauler_locations.find(
                          (l) => l.label === label,
                        );
                        if (match) {
                          setNewLocId(match.id);
                        }
                      }}
                    />
                  </Flex.Item>
                  <Flex.Item>
                    <NumberInput
                      minValue={0}
                      maxValue={hauler_limit_max}
                      step={5}
                      value={newLimit}
                      unit="sheets"
                      disabled={newUnlimited}
                      onChange={(value) => setNewLimit(value)}
                    />
                  </Flex.Item>
                  <Flex.Item>
                    <Button.Checkbox
                      checked={newUnlimited}
                      onClick={() => setNewUnlimited(!newUnlimited)}
                    >
                      Unlimited
                    </Button.Checkbox>
                  </Flex.Item>
                  <Flex.Item>
                    <Button
                      icon="plus"
                      color="good"
                      disabled={
                        !selectedMat ||
                        !selectedLoc ||
                        hauler_rules.length >= hauler_max_rules
                      }
                      onClick={() =>
                        act('hauler_add_rule', {
                          material: selectedMat.id,
                          location: selectedLoc.id,
                          limit: newLimit,
                          unlimited: newUnlimited,
                        })
                      }
                    >
                      Add Rule
                    </Button>
                  </Flex.Item>
                </Flex>
              </>
            ) : null}
          </Collapsible>
        ) : null}
      </Window.Content>
    </Window>
  );
};
