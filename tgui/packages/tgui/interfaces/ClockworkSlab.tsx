import { useState } from 'react';
import { Tabs } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { RecitalTab } from './ClockworkSlab/Recital';
import { RecollectionTab } from './ClockworkSlab/Recollection';
import { RecordsTab } from './ClockworkSlab/Records';
import { RepositoryTab } from './ClockworkSlab/Repository';
import { type Data } from './ClockworkSlab/types';

const TABS = [
  { id: 'recital', icon: 'recital', label: 'Recital' },
  { id: 'records', icon: 'records', label: 'Records' },
  { id: 'recollection', icon: 'recollection', label: 'Recollection' },
  { id: 'repository', icon: 'repository', label: 'Repository' },
];

export const ClockworkSlab = () => {
  useBackend<Data>();
  const [tab, setTab] = useState('recital');

  return (
    <Window width={760} height={560} theme="neutral" title="Clockwork Slab">
      <Window.Content scrollable>
        <Tabs>
          {TABS.map((entry) => (
            <Tabs.Tab
              key={entry.id}
              selected={tab === entry.id}
              leftSlot={
                <span className={`clockworkslab32x32 ${entry.icon}`} />
              }
              onClick={() => setTab(entry.id)}
            >
              {entry.label}
            </Tabs.Tab>
          ))}
        </Tabs>
        {tab === 'recital' && <RecitalTab />}
        {tab === 'records' && <RecordsTab />}
        {tab === 'recollection' && <RecollectionTab />}
        {tab === 'repository' && <RepositoryTab />}
      </Window.Content>
    </Window>
  );
};
