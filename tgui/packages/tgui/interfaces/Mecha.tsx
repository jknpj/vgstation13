// Copyright (c) 2026 /vg/station coders
// SPDX-License-Identifier: MIT

import { type ReactElement, type ReactNode, useEffect, useState } from 'react';
import { Floating, Icon, Input } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type MechaControlReadout = {
  label: string;
  value: string;
  warn: boolean;
};

type MechaControlButton = {
  action: string;
  label: string;
  icon: string;
  active: boolean;
  disabled: boolean;
  tip: string | null;
};

type MechaControls = {
  readouts: MechaControlReadout[];
  buttons: MechaControlButton[];
};

type MechaEquipment = {
  ref: string;
  name: string;
  desc: string;
  selected: boolean;
  active: boolean;
  toggleable: boolean;
  ready: boolean;
  cooldown: number;
  cooldown_max: number;
  ammo: number | null;
  ammo_max: number | null;
  rearmable: boolean | null;
  controls: MechaControls | null;
};

type EquipmentCategory = {
  slot: string;
  items: MechaEquipment[];
};

type Cell = {
  name: string;
  charge: number;
  maxcharge: number;
  percent: number;
};

type Tank = {
  pressure: number;
  temperature: number;
};

type Radio = {
  broadcasting: boolean;
  listening: boolean;
  subspace: boolean;
  frequency: number;
  frequency_text: string;
};

type CargoItem = {
  ref: string;
  name: string;
};

type LogEntry = {
  time: string;
  message: string;
};

type Data = {
  name: string;
  icon: string | null;
  occupant: string | null;
  is_pilot: boolean;
  can_eject: boolean;
  integrity: number;
  health: number;
  health_max: number;
  state: number;
  locked: boolean;
  lights: boolean;
  cursor: boolean;
  internal_tank: boolean;
  tank_valve: number;
  dna: string | null;
  add_req_access: boolean;
  maint_access: boolean;
  pressure: number;
  temperature: number;
  connected_port: boolean;
  has_internal_tank: boolean;
  max_equip: number;
  used_equip: number;
  tank: Tank | null;
  cell: Cell | null;
  radio: Radio | null;
  internal_damage: string[];
  can_repair_control: boolean;
  equipment: EquipmentCategory[];
  cargo: CargoItem[] | null;
  cargo_capacity: number;
  log: LogEntry[];
};

const SLOT_LABELS: Record<string, string> = {
  weapon: 'WPN',
  utility: 'UTL',
  medical: 'MED',
  special: 'SPC',
};

const HATCH_LABELS = ['Sealed', 'Bolts exposed', 'Bolts open'];

const integrityLevel = (integrity: number) =>
  integrity > 66 ? 'ok' : integrity > 33 ? 'warn' : 'crit';

const mod = (name: string, mods: Record<string, boolean> = {}) =>
  [
    `MechCockpit__${name}`,
    ...Object.keys(mods)
      .filter((key) => mods[key])
      .map((key) => `MechCockpit__${name}--${key}`),
  ].join(' ');

const cx = (...args: Array<string | false | null | undefined>) =>
  args.filter(Boolean).join(' ');

const Tip = (props: { content?: ReactNode; children: ReactElement }) => {
  const { content, children } = props;
  if (!content) {
    return children;
  }
  return (
    <Floating
      content={content}
      contentClasses="MechCockpit__tip"
      placement="top"
      hoverOpen
    >
      {children}
    </Floating>
  );
};

const useConfirm = (action: () => void, timeout = 2500) => {
  const [armed, setArmed] = useState(false);
  useEffect(() => {
    if (!armed) {
      return;
    }
    const timer = setTimeout(() => setArmed(false), timeout);
    return () => clearTimeout(timer);
  }, [armed, timeout]);
  const fire = () => {
    if (armed) {
      setArmed(false);
      action();
    } else {
      setArmed(true);
    }
  };
  return [armed, fire] as const;
};

export const Mecha = () => {
  const { data } = useBackend<Data>();
  const integrity = data.integrity;
  const internalDamage = data.internal_damage || [];
  const level = integrityLevel(integrity);
  const statusLevel =
    level === 'ok' && (internalDamage.length > 0 || !data.cell)
      ? 'warn'
      : level;

  return (
    <Window
      title={`${data.name} — Exosuit Interface`}
      width={640}
      height={452}
      theme="retro_green"
    >
      <Window.Content fitted>
        <div className={cx('MechCockpit', `MechCockpit--${statusLevel}`)}>
          <Alerts />
          <div className="MechCockpit__main">
            <Chassis level={level} />
            <div className="MechCockpit__side">
              <Hardpoints />
              <Tabs />
            </div>
          </div>
          <BottomBar />
          <div className="MechCockpit__scanlines" />
        </div>
      </Window.Content>
    </Window>
  );
};

const Panel = (props: {
  title: ReactNode;
  aside?: ReactNode;
  className?: string;
  children: ReactNode;
}) => {
  const { title, aside, className, children } = props;
  return (
    <div className={cx('MechCockpit__panel', className)}>
      <div className="MechCockpit__panelTitle">
        <span>{title}</span>
        {aside !== undefined && (
          <span className="MechCockpit__panelAside">{aside}</span>
        )}
      </div>
      {children}
    </div>
  );
};

const Key = (props: {
  icon?: string;
  label?: ReactNode;
  tip?: string;
  on?: boolean;
  danger?: boolean;
  armed?: boolean;
  disabled?: boolean;
  square?: boolean;
  onClick?: () => void;
}) => {
  const { icon, label, tip, on, danger, armed, disabled, square, onClick } =
    props;
  const button = (
    <button
      type="button"
      className={mod('key', {
        on: !!on,
        danger: !!danger,
        armed: !!armed,
        disabled: !!disabled,
        square: !!square,
      })}
      disabled={disabled}
      onClick={(event) => {
        event.stopPropagation();
        onClick?.();
      }}
    >
      {!!icon && <Icon name={icon} />}
      {label !== undefined && <span>{label}</span>}
    </button>
  );
  return <Tip content={tip}>{button}</Tip>;
};

const ConfirmKey = (props: {
  icon: string;
  label?: ReactNode;
  tip?: string;
  disabled?: boolean;
  square?: boolean;
  onFire: () => void;
}) => {
  const { icon, label, tip, disabled, square, onFire } = props;
  const [armed, fire] = useConfirm(onFire);
  return (
    <Key
      icon={armed ? 'question' : icon}
      label={armed ? 'Confirm' : label}
      tip={armed ? 'Press again to confirm' : tip}
      armed={armed}
      danger
      disabled={disabled}
      square={square}
      onClick={fire}
    />
  );
};

const Alerts = () => {
  const { data } = useBackend<Data>();
  const damage = data.internal_damage || [];
  if (data.is_pilot && data.cell && damage.length === 0) {
    return null;
  }
  return (
    <div className="MechCockpit__alerts">
      {!data.is_pilot && (
        <span className={mod('alert', { note: true })}>
          <Icon name="wrench" /> Maintenance view: controls locked
        </span>
      )}
      {!data.cell && (
        <span className="MechCockpit__alert">
          <Icon name="battery-empty" /> No power cell
        </span>
      )}
      {damage.map((entry) => (
        <span className="MechCockpit__alert" key={entry}>
          <Icon name="exclamation-triangle" /> {entry}
        </span>
      ))}
    </div>
  );
};

const Gauge = (props: { level: string }) => {
  const { data } = useBackend<Data>();
  const integrity = Math.max(0, Math.min(100, data.integrity));
  const lit = Math.round((integrity / 100) * 40);
  const ticks: ReactNode[] = [];
  for (let i = 0; i < 40; i++) {
    const angle = -135 + (270 * i) / 39;
    ticks.push(
      <line
        key={i}
        x1="80"
        y1="5"
        x2="80"
        y2={i % 5 === 0 ? 19 : 16}
        transform={`rotate(${angle} 80 80)`}
        className={mod('tick', { lit: i < lit })}
      />,
    );
  }
  return (
    <div className={mod('gauge', { [props.level]: true })}>
      <svg viewBox="0 0 160 160">
        <path
          className="MechCockpit__gaugeRail"
          d="M 36.9 123.1 A 61 61 0 1 1 123.1 123.1"
        />
        <circle className="MechCockpit__gaugeCore" cx="80" cy="80" r="44" />
        {ticks}
      </svg>
      {!!data.icon && (
        <img
          className="MechCockpit__sprite"
          src={`data:image/png;base64,${data.icon}`}
          alt=""
        />
      )}
      <div className="MechCockpit__gaugeValue">
        {data.integrity}
        <small>%</small>
      </div>
      <div className="MechCockpit__gaugeLabel">
        Hull {Math.round(data.health)}/{data.health_max}
      </div>
    </div>
  );
};

const Chassis = (props: { level: string }) => {
  const { data } = useBackend<Data>();
  const cell = data.cell;
  const cellPercent = cell ? Math.round(cell.percent) : 0;
  const cellLevel = integrityLevel(cellPercent);
  const cellBars = Math.round((cellPercent / 100) * 20);
  const cabinWarn =
    !!data.has_internal_tank && (data.pressure < 70 || data.pressure > 140);
  const tempWarn =
    !!data.has_internal_tank && (data.temperature < 0 || data.temperature > 45);
  return (
    <Panel title="Chassis" className="MechCockpit__vitals">
      <Gauge level={props.level} />
      <div className="MechCockpit__readouts">
        <div className="MechCockpit__readout">
          <span>Pilot</span>
          <b className="MechCockpit__value">{data.occupant || 'Vacant'}</b>
        </div>
        <div className="MechCockpit__readout">
          <span>Hatch</span>
          <b className={mod('value', { warn: data.state > 0 })}>
            {HATCH_LABELS[data.state] || 'Unknown'}
          </b>
        </div>
        <div className="MechCockpit__readout">
          <span>Pwr</span>
          <div className={mod('cells', { [cellLevel]: true })}>
            {Array.from({ length: 20 }, (_, index) => (
              <i key={index} className={index < cellBars ? 'lit' : undefined} />
            ))}
          </div>
          <b>{cell ? `${cellPercent}%` : '--'}</b>
        </div>
        <div className={mod('readout', { sub: true })}>
          {cell
            ? `${Math.round(cell.charge)} / ${cell.maxcharge} u`
            : 'No cell installed'}
        </div>
        <div className="MechCockpit__readout">
          <span>Cabin</span>
          {data.has_internal_tank ? (
            <>
              <b className={mod('value', { warn: cabinWarn })}>
                {data.pressure.toFixed(1)}
                <small>kPa</small>
              </b>
              <b className={mod('value', { warn: tempWarn })}>
                {data.temperature.toFixed(1)}
                <small>°C</small>
              </b>
            </>
          ) : (
            <b className="MechCockpit__value">Open</b>
          )}
        </div>
        {data.tank !== null && (
          <div className="MechCockpit__readout">
            <span>Tank</span>
            <b
              className={mod('value', {
                warn: data.tank.pressure < 200,
              })}
            >
              {data.tank.pressure.toFixed(0)}
              <small>kPa</small>
            </b>
            <b className="MechCockpit__value">
              {data.tank.temperature.toFixed(1)}
              <small>°C</small>
            </b>
          </div>
        )}
        {!!data.has_internal_tank && (
          <div className={mod('readout', { sub: true })}>
            Feed valve {data.tank_valve} kPa
          </div>
        )}
      </div>
    </Panel>
  );
};

const Hardpoint = (props: { slot: string; item: MechaEquipment }) => {
  const { act, data } = useBackend<Data>();
  const { slot, item } = props;
  const isPilot = data.is_pilot;
  const cooling = !item.ready && item.cooldown > 0;
  const off = !!item.toggleable && !item.active;
  const hasAmmo = item.ammo !== null && item.ammo_max !== null;
  const dry = hasAmmo && item.ammo === 0;

  let status: ReactNode = 'Rdy';
  if (cooling) {
    status = (
      <>
        {item.cooldown.toFixed(1)}
        <small>sec</small>
      </>
    );
  } else if (item.toggleable) {
    status = item.active ? 'On' : 'Off';
  } else if (dry) {
    status = 'Dry';
  } else if (!item.ready) {
    status = 'Busy';
  }

  const coolPercent =
    cooling && item.cooldown_max > 0
      ? Math.min(100, (item.cooldown / item.cooldown_max) * 100)
      : 0;

  const row = (
    <div
      className={mod('hardpoint', {
        selected: item.selected,
        cooling,
        off,
        dry,
        locked: !isPilot,
      })}
      onClick={() => isPilot && act('select_equip', { ref: item.ref })}
    >
      <span className="MechCockpit__hpSlot">{SLOT_LABELS[slot] || slot}</span>
      <span className="MechCockpit__hpName">{item.name}</span>
      {hasAmmo && (
        <span className="MechCockpit__hpAmmo">
          {item.ammo}
          <small>/{item.ammo_max}</small>
        </span>
      )}
      <span className="MechCockpit__hpStatus">{status}</span>
      <span className="MechCockpit__hpKeys">
        {hasAmmo && item.rearmable !== false && (
          <Key
            square
            icon="redo"
            tip="Rearm"
            disabled={!isPilot || item.ammo === item.ammo_max}
            onClick={() => act('rearm_equip', { ref: item.ref })}
          />
        )}
        <Key
          square
          icon={item.toggleable ? 'power-off' : 'crosshairs'}
          tip={item.toggleable ? 'Toggle' : 'Use'}
          on={!!item.toggleable && item.active}
          disabled={!isPilot}
          onClick={() => act('activate_equip', { ref: item.ref })}
        />
        <ConfirmKey
          square
          icon="eject"
          tip="Detach"
          disabled={!isPilot}
          onFire={() => act('detach_equip', { ref: item.ref })}
        />
      </span>
      <i className="MechCockpit__hpCool" style={{ width: `${coolPercent}%` }} />
    </div>
  );
  return <Tip content={item.desc}>{row}</Tip>;
};

const Hardpoints = () => {
  const { data } = useBackend<Data>();
  const used = data.used_equip;
  const max = data.max_equip;
  const empty = Math.max(0, max - used);
  return (
    <Panel
      title="Hardpoints"
      aside={`${used}/${max}`}
      className="MechCockpit__hardpoints"
    >
      <div className="MechCockpit__scroll">
        {(data.equipment || []).map((category) =>
          category.items.map((item) => (
            <Hardpoint key={item.ref} slot={category.slot} item={item} />
          )),
        )}
        {Array.from({ length: empty }, (_, index) => (
          <div className={mod('hardpoint', { empty: true })} key={index}>
            <span className="MechCockpit__hpSlot">---</span>
            <span className="MechCockpit__hpName">Empty hardpoint</span>
          </div>
        ))}
      </div>
    </Panel>
  );
};

const Comms = () => {
  const { act, data } = useBackend<Data>();
  const radio = data.radio;
  const isPilot = data.is_pilot;
  if (!radio) {
    return <div className="MechCockpit__empty">No radio installed</div>;
  }
  const delta = (amount: number) => () => act('radio_freq', { delta: amount });
  return (
    <div className="MechCockpit__comms">
      <div className="MechCockpit__tuner">
        <Key
          square
          icon="angle-double-left"
          tip="Decrease frequency by 10"
          disabled={!isPilot}
          onClick={delta(-10)}
        />
        <Key
          square
          icon="angle-left"
          tip="Decrease frequency by 2"
          disabled={!isPilot}
          onClick={delta(-2)}
        />
        <div className="MechCockpit__freq">
          {radio.frequency_text}
          <small>kHz</small>
        </div>
        <Key
          square
          icon="angle-right"
          tip="Increase frequency by 2"
          disabled={!isPilot}
          onClick={delta(2)}
        />
        <Key
          square
          icon="angle-double-right"
          tip="Increase frequency by 10"
          disabled={!isPilot}
          onClick={delta(10)}
        />
      </div>
      <div className="MechCockpit__keys">
        <Key
          icon="microphone"
          label="Mic"
          tip="Microphone: transmit"
          on={radio.broadcasting}
          disabled={!isPilot}
          onClick={() => act('radio_mic')}
        />
        <Key
          icon="volume-up"
          label="Speaker"
          tip="Speaker: receive"
          on={radio.listening}
          disabled={!isPilot}
          onClick={() => act('radio_speaker')}
        />
        <Key
          icon="satellite-dish"
          label="Subspace"
          tip="Subspace transmission"
          on={radio.subspace}
          disabled={!isPilot}
          onClick={() => act('radio_subspace')}
        />
      </div>
    </div>
  );
};

const Cargo = () => {
  const { act, data } = useBackend<Data>();
  const cargo = data.cargo;
  if (!cargo || cargo.length === 0) {
    return <div className="MechCockpit__empty">Cargo bay empty</div>;
  }
  return (
    <div className="MechCockpit__scroll">
      {cargo.map((item) => (
        <div className="MechCockpit__row" key={item.ref}>
          <span>{item.name}</span>
          <Key
            icon="eject"
            label="Unload"
            tip="Unload this item from cargo"
            disabled={!data.is_pilot}
            onClick={() => act('unload_cargo', { ref: item.ref })}
          />
        </div>
      ))}
    </div>
  );
};

const Prompt = (props: {
  label: string;
  initial: string;
  maxLength?: number;
  onClose: () => void;
  onSubmit: (value: string) => void;
}) => {
  const { label, initial, maxLength, onClose, onSubmit } = props;
  const [value, setValue] = useState(initial);
  return (
    <div className="MechCockpit__prompt">
      <span>{label}</span>
      <Input
        autoFocus
        fluid
        value={value}
        maxLength={maxLength}
        onChange={setValue}
        onEnter={() => onSubmit(value)}
      />
      <div className="MechCockpit__keys">
        <Key
          icon="check"
          label="Set"
          tip="Apply this value"
          onClick={() => onSubmit(value)}
        />
        <Key
          icon="times"
          label="Cancel"
          tip="Discard and go back"
          onClick={onClose}
        />
      </div>
    </div>
  );
};

const Settings = () => {
  const { act, data } = useBackend<Data>();
  const [prompt, setPrompt] = useState<'rename' | 'valve' | null>(null);
  if (prompt === 'rename') {
    return (
      <Prompt
        label="Exosuit designation"
        initial={data.name}
        maxLength={40}
        onClose={() => setPrompt(null)}
        onSubmit={(name) => {
          act('rename', { name });
          setPrompt(null);
        }}
      />
    );
  }
  if (prompt === 'valve') {
    return (
      <Prompt
        label="Tank feed pressure, kPa (0 to 1000)"
        initial={String(data.tank_valve)}
        onClose={() => setPrompt(null)}
        onSubmit={(value) => {
          act('set_tank_valve', { pressure: Number(value) });
          setPrompt(null);
        }}
      />
    );
  }
  return (
    <div className={cx('MechCockpit__keys', 'MechCockpit__keys--grid')}>
      <Key
        icon="pen"
        label="Rename"
        tip="Change the exosuit designation"
        onClick={() => setPrompt('rename')}
      />
      <Key
        icon="mouse-pointer"
        label="Cursor"
        tip="Toggle the mech mouse cursor"
        on={!!data.cursor}
        onClick={() => act('toggle_cursor')}
      />
      {!!data.has_internal_tank && (
        <Key
          icon="tachometer-alt"
          label="Feed valve"
          tip="Set the internal tank feed pressure"
          onClick={() => setPrompt('valve')}
        />
      )}
      <Key
        icon="fingerprint"
        label="DNA lock"
        tip={
          data.dna
            ? `Locked to ${data.dna}. Click to reset.`
            : 'Require the pilot DNA to enter'
        }
        on={!!data.dna}
        onClick={() => act(data.dna ? 'reset_dna' : 'dna_lock')}
      />
      <Key
        icon="id-card"
        label="ID upload"
        tip="Allow an ID card to be registered for access"
        on={!!data.add_req_access}
        onClick={() => act('toggle_id_upload')}
      />
      <Key
        icon="wrench"
        label="Maint access"
        tip="Allow maintenance access to the cabin"
        on={!!data.maint_access}
        onClick={() => act('toggle_maint_access')}
      />
      <Key
        icon="window-restore"
        label="Legacy systems"
        tip="Opens the legacy exosuit window"
        onClick={() => act('open_legacy')}
      />
      {!!data.can_repair_control && (
        <ConfirmKey
          icon="sync"
          label="Recalibrate"
          tip="10 second coordination recalibration"
          onFire={() => act('repair_control')}
        />
      )}
    </div>
  );
};

const Log = () => {
  const { data } = useBackend<Data>();
  const log = data.log || [];
  if (log.length === 0) {
    return <div className="MechCockpit__empty">No entries</div>;
  }
  return (
    <div className={cx('MechCockpit__scroll', 'MechCockpit__log')}>
      {log
        .slice()
        .reverse()
        .map((entry, index) => (
          <div key={log.length - index}>
            <span>{entry.time}</span>
            {entry.message}
          </div>
        ))}
    </div>
  );
};

const Module = () => {
  const { act, data } = useBackend<Data>();
  const category = (data.equipment || []).find((entry) =>
    entry.items.some((item) => item.selected),
  );
  const selected = category?.items.find((item) => item.selected);
  if (!category || !selected) {
    return <div className="MechCockpit__empty">No module selected</div>;
  }
  const readouts = selected.controls?.readouts || [];
  const buttons = selected.controls?.buttons || [];
  return (
    <div className="MechCockpit__module">
      <div className="MechCockpit__moduleHead">
        <span className="MechCockpit__hpSlot">
          {SLOT_LABELS[category.slot] || category.slot}
        </span>
        <span className="MechCockpit__hpName">{selected.name}</span>
        <span className="MechCockpit__hpStatus">
          {selected.ready ? 'Rdy' : 'Busy'}
        </span>
      </div>
      <div className="MechCockpit__moduleDesc">{selected.desc}</div>
      {readouts.length > 0 && (
        <div className="MechCockpit__moduleReadouts">
          {readouts.map((readout) => (
            <div className="MechCockpit__readout" key={readout.label}>
              <span>{readout.label}</span>
              <b className={mod('value', { warn: readout.warn })}>
                {readout.value}
              </b>
            </div>
          ))}
        </div>
      )}
      {buttons.length > 0 && (
        <div className="MechCockpit__keys MechCockpit__keys--module">
          {buttons.map((button) => (
            <Key
              key={button.action}
              icon={button.icon}
              label={button.label}
              tip={button.tip || undefined}
              on={button.active}
              disabled={button.disabled || !data.is_pilot}
              onClick={() =>
                act('equip_action', {
                  ref: selected.ref,
                  action: button.action,
                })
              }
            />
          ))}
        </div>
      )}
    </div>
  );
};

const Tabs = () => {
  const { data } = useBackend<Data>();
  const [tab, setTab] = useState('comms');
  const tabs: Array<{
    id: string;
    label: string;
    tip: string;
    body: ReactNode;
  }> = [
    {
      id: 'comms',
      label: 'Comms',
      tip: 'Radio frequency and microphone controls',
      body: <Comms />,
    },
  ];
  if (data.cargo !== null) {
    tabs.push({
      id: 'cargo',
      label: `Cargo ${data.cargo.length}/${data.cargo_capacity}`,
      tip: 'Stored cargo; unload items one at a time',
      body: <Cargo />,
    });
  }
  tabs.push({
    id: 'module',
    label: 'Module',
    tip: 'Controls for the selected hardpoint',
    body: <Module />,
  });
  if (data.is_pilot) {
    tabs.push({
      id: 'systems',
      label: 'Systems',
      tip: 'Exosuit settings: rename, locks, access',
      body: <Settings />,
    });
  }
  tabs.push({
    id: 'log',
    label: 'Log',
    tip: 'Recent exosuit events',
    body: <Log />,
  });
  const active = tabs.find((entry) => entry.id === tab) || tabs[0];
  return (
    <div className={cx('MechCockpit__panel', 'MechCockpit__bay')}>
      <div className="MechCockpit__tabs">
        {tabs.map((entry) => (
          <Tip key={entry.id} content={entry.tip}>
            <button
              type="button"
              className={mod('tab', { selected: entry.id === active.id })}
              onClick={() => setTab(entry.id)}
            >
              {entry.label}
            </button>
          </Tip>
        ))}
      </div>
      <div className="MechCockpit__bayBody">{active.body}</div>
    </div>
  );
};

const Switch = (props: {
  icon: string;
  label: string;
  tip?: string;
  on?: boolean;
  disabled?: boolean;
  onClick: () => void;
}) => {
  const { icon, label, tip, on, disabled, onClick } = props;
  const button = (
    <button
      type="button"
      className={mod('switch', { on: !!on, disabled: !!disabled })}
      disabled={disabled}
      onClick={onClick}
    >
      <i />
      <Icon name={icon} />
      <span>{label}</span>
    </button>
  );
  return <Tip content={tip}>{button}</Tip>;
};

const BottomBar = () => {
  const { act, data } = useBackend<Data>();
  const isPilot = data.is_pilot;
  const canEject = data.can_eject;
  const [armed, fire] = useConfirm(() => act('eject'));
  return (
    <div className="MechCockpit__switches">
      <Switch
        icon="lightbulb"
        label="Lights"
        tip="Toggle cabin lights"
        on={!!data.lights}
        disabled={!isPilot}
        onClick={() => act('toggle_lights')}
      />
      <Switch
        icon="compass"
        label="Dir lock"
        tip="Keep facing the current direction while moving"
        on={!!data.locked}
        disabled={!isPilot}
        onClick={() => act('toggle_lock')}
      />
      {!!data.has_internal_tank && (
        <Switch
          icon="wind"
          label="Tank air"
          tip="Breathe from the internal airtank"
          on={!!data.internal_tank}
          disabled={!isPilot}
          onClick={() => act('toggle_internal_tank')}
        />
      )}
      {!!data.has_internal_tank && (
        <Switch
          icon="plug"
          label="Gas port"
          tip="Connect the internal gas tank to a gas port"
          on={!!data.connected_port}
          disabled={!isPilot}
          onClick={() => act('toggle_port')}
        />
      )}
      <Tip
        content={armed ? 'Press again to confirm ejection' : 'Eject the pilot'}
      >
        <button
          type="button"
          className={mod('eject', { armed, disabled: !canEject })}
          disabled={!canEject}
          onClick={fire}
        >
          <span>
            <Icon name="eject" /> {armed ? 'Confirm' : 'Eject'}
          </span>
        </button>
      </Tip>
    </div>
  );
};
