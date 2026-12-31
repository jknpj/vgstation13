import { Section } from 'tgui-core/components';

import { useBackend } from '../../backend';
import { type Data } from './types';

export const RecollectionTab = () => {
  const { data } = useBackend<Data>();
  const { guide } = data;
  return (
    <>
      {guide.map((entry) => (
        <Section key={entry.title} title={entry.title}>
          {entry.body}
        </Section>
      ))}
    </>
  );
};
