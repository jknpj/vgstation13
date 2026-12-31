import { Box, Button, Flex, Section } from 'tgui-core/components';

import { useBackend } from '../../backend';
import { ComponentSprite, PipRow } from './common';
import { type Data } from './types';

export const RepositoryTab = () => {
  const { act, data } = useBackend<Data>();
  const {
    components,
    focus,
    focus_change_ready,
    slab,
    pool,
    slab_capacity,
    pool_capacity,
  } = data;
  return (
    <>
      <Section title="Focus">
        <Box mb={1} italic color="label">
          Choose the component your slab makes.
        </Box>
        {!focus_change_ready && (
          <Box mb={1} italic color="average">
            The cogs are still settling.
          </Box>
        )}
        <Flex wrap>
          {components.map((component) => (
            <Flex.Item key={component.id} m={1}>
              <Button
                disabled={!focus_change_ready}
                selected={focus === component.id}
                onClick={() =>
                  act('set_focus', { component: component.id })
                }
              >
                <ComponentSprite id={component.id} />
                <span style={{ marginLeft: '4px' }}>{component.name}</span>
                <span style={{ marginLeft: '4px', opacity: 0.7 }}>
                  ({component.role})
                </span>
              </Button>
            </Flex.Item>
          ))}
        </Flex>
      </Section>
      <Section title="Slab and Pool">
        {components.map((component) => (
          <Flex key={component.id} align="center" mb={1}>
            <Flex.Item width="200px">
              <ComponentSprite id={component.id} /> {component.name}
            </Flex.Item>
            <Flex.Item width="160px">
              <PipRow
                value={slab[component.id] || 0}
                capacity={slab_capacity}
              />
            </Flex.Item>
            <Flex.Item width="160px">
              <PipRow
                value={pool[component.id] || 0}
                capacity={pool_capacity}
              />
            </Flex.Item>
            <Flex.Item color="label">{component.role}</Flex.Item>
          </Flex>
        ))}
      </Section>
    </>
  );
};
