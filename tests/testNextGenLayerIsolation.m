function testNextGenLayerIsolation()
% testNextGenLayerIsolation  新層（functions/field/）が旧層の点サンプル API を
%                            参照していないことを機械的に確認する
%
%   Issue #32 の受入条件「新層が旧コードを参照しないことを確認する手順」を
%   テストとして実行可能な形にしたもの。
%   仕分けの正本は docs/decisions/decisions.md の
%   「2026-12-05 次世代で引き継ぐもの・捨てるもの」。
%
%   判定方法:
%       functions/field/ 配下の .m ファイルの**コード行**から、
%       「捨てる」と判定した旧層の関数名を探す。1件でも見つかれば FAIL。
%       行頭が % の行（コメント専用行）は除外する。旧層の式・符号規約・
%       時間規約を文書として参照することは意図的に許す
%       （例: calcIntensityPair.m の時間規約 e^{+jwt} を継承している旨の記載）。
%       禁止するのは**呼び出し**であって言及ではない。
%
%   既知の限界: コード行の末尾コメントに旧層の名前を書くと誤検出する。
%       その場合は行頭コメントへ移すこと。
%
%   この一覧を変えるときは decisions.md の仕分けも一緒に更新すること。

    thisFile = mfilename('fullpath');
    repoRoot = fileparts(fileparts(thisFile));
    fieldDir = fullfile(repoRoot, 'functions', 'field');

    assert(isfolder(fieldDir), ...
        'testNextGenLayerIsolation: functions/field が見つかりません: %s', fieldDir);

    % 「捨てる」と判定した旧層の API（点サンプル前提・p-p 法固有）
    legacyNames = { ...
        'loadBytes', ...        % 1ファイル=1計測点、時刻列なし
        'exportBytes', ...      % 同じバイナリ契約への書き戻し
        'exportCsv', ...        % 行=計測点、時刻列なし
        'loadSetting', ...      % Setting.txt（点サンプルの計測条件）
        'generateTestData', ... % measurepoint_*.bytes の生成
        'applyRotation', ...    % data(i).posX... の構造体配列前提
        'applyTranslation', ...
        'filterPoints', ...
        'plotScatter3d', ...    % data(i).posX... ＋ Z反転の表示規約
        'plotIntensityMap', ...
        'plotVectorField', ...
        'calcIntensityPair'};   % p-p 法の式そのもの

    files = dir(fullfile(fieldDir, '*.m'));
    assert(~isempty(files), ...
        'testNextGenLayerIsolation: functions/field に .m がありません');

    violations = {};

    for i = 1:numel(files)
        filePath = fullfile(files(i).folder, files(i).name);
        fid = fopen(filePath, 'r');
        assert(fid ~= -1, ...
            'testNextGenLayerIsolation: ファイルを開けません: %s', filePath);
        content = fread(fid, inf, '*char').';
        fclose(fid);
        content = stripCommentLines(content);

        for j = 1:numel(legacyNames)
            if ~isempty(strfind(content, legacyNames{j}))
                violations{end + 1} = sprintf('%s が %s を参照している', ...
                    files(i).name, legacyNames{j}); %#ok<AGROW>
            end
        end
    end

    if ~isempty(violations)
        error('testNextGenLayerIsolation: 新層が旧層を参照しています:\n  %s', ...
            strjoin(violations, sprintf('\n  ')));
    end

    % 逆方向も確認する: 旧層は新層を知らないままでよい（結合を増やさない）
    legacyDirs = {fullfile(repoRoot, 'functions', 'io'), ...
                  fullfile(repoRoot, 'functions', 'transform'), ...
                  fullfile(repoRoot, 'functions', 'vis'), ...
                  fullfile(repoRoot, 'functions', 'acoustic')};
    fieldFiles = dir(fullfile(fieldDir, '*.m'));
    fieldNames = cell(1, numel(fieldFiles));
    for i = 1:numel(fieldFiles)
        [~, fieldNames{i}] = fileparts(fieldFiles(i).name);
    end

    reverseViolations = {};
    for d = 1:numel(legacyDirs)
        if ~isfolder(legacyDirs{d})
            continue;
        end
        oldFiles = dir(fullfile(legacyDirs{d}, '*.m'));
        for i = 1:numel(oldFiles)
            filePath = fullfile(oldFiles(i).folder, oldFiles(i).name);
            fid = fopen(filePath, 'r');
            assert(fid ~= -1, ...
                'testNextGenLayerIsolation: ファイルを開けません: %s', filePath);
            content = fread(fid, inf, '*char').';
            fclose(fid);
            content = stripCommentLines(content);
            for j = 1:numel(fieldNames)
                if ~isempty(strfind(content, fieldNames{j}))
                    reverseViolations{end + 1} = sprintf('%s が新層の %s を参照している', ...
                        oldFiles(i).name, fieldNames{j}); %#ok<AGROW>
                end
            end
        end
    end

    if ~isempty(reverseViolations)
        error('testNextGenLayerIsolation: 旧層が新層を参照しています:\n  %s', ...
            strjoin(reverseViolations, sprintf('\n  ')));
    end
end

function out = stripCommentLines(content)
% 行頭が % のコメント専用行を落として、コード行だけを空白で連結して返す。
% 戻り値は部分文字列検索にしか使わないので、行の区切りは空白でよい。
% 改行での分割は regexp の 'split' を使う（newline 関数は Octave に無い）。
    lines = regexp(content, '\n', 'split');
    keep = {};
    for i = 1:numel(lines)
        trimmed = strtrim(lines{i});
        if ~isempty(trimmed) && trimmed(1) == '%'
            continue;
        end
        keep{end + 1} = lines{i}; %#ok<AGROW>
    end
    out = strjoin(keep, ' ');
end
