import React, { useMemo } from 'react';
import Markdown, { type Components } from 'react-markdown';
import { Copy, Play } from 'lucide-react';

interface AiMessageContentProps {
  text: string;
  onUseCodeAndRun?: (code: string) => void;
}

export const AiMessageContent = React.memo(function AiMessageContent({ text, onUseCodeAndRun }: AiMessageContentProps) {
  const components = useMemo<Components>(() => ({
    a: ({ href, children }) => href
      ? <a href={href} target="_blank" rel="noopener noreferrer">{children}</a>
      : <>{children}</>,
    pre: ({ node, children }) => {
      const code = node?.children[0];
      if (!onUseCodeAndRun || code?.type !== 'element' || code.tagName !== 'code') return <pre>{children}</pre>;
      const content = code.children[0];
      if (content?.type !== 'text') return <pre>{children}</pre>;
      const className = code.properties.className;
      const language = Array.isArray(className) ? className[0] : className;
      const canRun = !language || language === 'language-asm' || language === 'language-subleq';
      return (
        <div className="ai-code">
          <pre>{children}</pre>
          <div className="ai-code-actions">
            {canRun && (
              <button type="button" className="btn-primary btn-sm" onClick={() => onUseCodeAndRun(content.value)}>
                <Play size={13} /> Use this code &amp; run
              </button>
            )}
            <button type="button" className="btn-secondary btn-sm" onClick={() => void navigator.clipboard?.writeText(content.value)}>
              <Copy size={13} /> Copy
            </button>
          </div>
        </div>
      );
    },
  }), [onUseCodeAndRun]);

  return (
    <div className="ai-markdown">
      <Markdown skipHtml disallowedElements={['img']} components={components}
        urlTransform={(url) => /^https?:\/\//i.test(url) ? url : undefined}>
        {text}
      </Markdown>
    </div>
  );
});
