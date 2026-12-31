import { useState } from 'react';
import {
  Box,
  Button,
  Flex,
  Icon,
  Input,
  NoticeBox,
  ProgressBar,
  Section,
} from 'tgui-core/components';

import { useBackend } from '../../backend';
import { CostIcons } from './common';
import { type Data, type Scripture, TIER_NAMES, TIER_ORDER } from './types';

const MAX_MESSAGE_LEN = 1024;

const InvokerIcons = (props: { count: number }) => (
  <>
    {Array.from({ length: Math.max(0, props.count) }, (_, index) => (
      <Icon key={index} name="user" />
    ))}
  </>
);

const ScriptureRow = (props: { entry: Scripture; quickbindFull: boolean }) => {
  const { act } = useBackend<Data>();
  const { entry, quickbindFull } = props;
  const hasHeld = Object.values(entry.held || {}).some((count) => count > 0);
  const hasConsumed = Object.values(entry.consumed || {}).some(
    (count) => count > 0,
  );
  return (
    <Box
      mb={1}
      pb={1}
      style={{ borderBottom: '1px solid #3a3324' }}
    >
      <Flex align="center">
        <Flex.Item grow basis={0}>
          <Box inline bold>
            {entry.name}
          </Box>
          {!!entry.plain_role && (
            <Box inline ml={1} italic color="label">
              ({entry.plain_role})
            </Box>
          )}
          <Box mt={1}>
            {!!hasHeld && (
              <span>
                Held <CostIcons costs={entry.held} />
              </span>
            )}
            {!!hasConsumed && (
              <span style={{ marginLeft: '8px' }}>
                Spent <CostIcons costs={entry.consumed} />
              </span>
            )}
            {entry.invokers > 1 && (
              <span style={{ marginLeft: '8px' }}>
                Invokers <InvokerIcons count={entry.invokers} />
              </span>
            )}
          </Box>
          {!!entry.desc && (
            <Box mt={1} color="label">
              {entry.desc}
            </Box>
          )}
        </Flex.Item>
        <Flex.Item ml={1}>
          <Button
            icon="book"
            disabled={!entry.available}
            tooltip={entry.blocked_reason || 'Recite this scripture'}
            onClick={() => act('recite', { scripture: entry.id })}
          >
            Recite
          </Button>
        </Flex.Item>
        {!!entry.quickbind_allowed && (
          <Flex.Item ml={1}>
            {entry.bound ? (
              <Button
                icon="times"
                onClick={() => act('unbind', { scripture: entry.id })}
              >
                Unbind
              </Button>
            ) : (
              <Button
                icon="thumbtack"
                disabled={quickbindFull}
                tooltip={quickbindFull ? 'All quickbind slots are full' : ''}
                onClick={() => act('quickbind', { scripture: entry.id })}
              >
                Quickbind
              </Button>
            )}
          </Flex.Item>
        )}
      </Flex>
    </Box>
  );
};

export const RecitalTab = () => {
  const { act, data } = useBackend<Data>();
  const {
    hierophant_active,
    hierophant_progress,
    production,
    production_active,
    quickbind_full,
    scripture,
  } = data;
  const [message, setMessage] = useState('');
  const sendMessage = () => {
    if (!message.trim()) {
      return;
    }
    act('hierophant', { message });
    setMessage('');
  };
  return (
    <>
      <Section title="Hierophant">
        <Flex align="center">
          <Flex.Item grow basis={0}>
            <Input
              fluid
              maxLength={MAX_MESSAGE_LEN}
              placeholder="Speak to every servant..."
              value={message}
              onChange={setMessage}
              onEnter={sendMessage}
            />
          </Flex.Item>
          <Flex.Item ml={1}>
            <Button
              icon="paper-plane"
              disabled={!message.trim()}
              onClick={sendMessage}
            >
              Send
            </Button>
          </Flex.Item>
        </Flex>
        {!!hierophant_active && (
          <Box mt={1}>
            <Box mb={1} italic>
              The Hierophant link is open.
            </Box>
            <ProgressBar value={hierophant_progress || 0} empty />
          </Box>
        )}
      </Section>
      <Section title="Slab">
        <Flex align="center">
          <Flex.Item width="120px">Production</Flex.Item>
          <Flex.Item grow basis={0}>
            <ProgressBar value={production || 0} empty />
          </Flex.Item>
        </Flex>
        {!production_active && (
          <Box mt={1} italic color="label">
            Hold the slab to make components.
          </Box>
        )}
      </Section>
      {TIER_ORDER.map((tierIndex) => {
        const list = scripture
          .filter((entry) => entry.tier === tierIndex)
          .sort((a, b) => a.name.localeCompare(b.name));
        if (!list.length) {
          return null;
        }
        const unlocked = list.some((entry) => entry.unlocked);
        return (
          <Section key={tierIndex} title={TIER_NAMES[tierIndex]}>
            {!unlocked && (
              <NoticeBox>This tier is not yet unlocked.</NoticeBox>
            )}
            {list.map((entry) => (
              <ScriptureRow
                key={entry.id}
                entry={entry}
                quickbindFull={!!quickbind_full}
              />
            ))}
          </Section>
        );
      })}
    </>
  );
};
