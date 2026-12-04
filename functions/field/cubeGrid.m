function gridPos = cubeGrid(sideLength, nPerAxis, centerPos)
% cubeGrid  立方体領域の等間隔評価グリッド
%
%   gridPos = cubeGrid(sideLength, nPerAxis)
%   gridPos = cubeGrid(sideLength, nPerAxis, centerPos)
%
%   入力:
%       sideLength - 立方体の1辺の長さ [m]（> 0）
%       nPerAxis   - 各軸の点数（>= 2）
%       centerPos  - 立方体の中心 [3 x 1] [m]（省略時は原点）
%
%   出力:
%       gridPos - グリッド点 [3 x nPerAxis^3] [m]
%
%   グリッド間隔は sideLength/(nPerAxis-1) [m]。
%   旧 Unity 実装の既定補間グリッド間隔 0.05 m との関係は
%   docs/specs の評価枠組み文書に記録する。

    assert(isscalar(sideLength) && sideLength > 0, ...
        'cubeGrid: sideLength は正のスカラーで指定してください');
    assert(isscalar(nPerAxis) && nPerAxis >= 2 && nPerAxis == round(nPerAxis), ...
        'cubeGrid: nPerAxis は 2 以上の整数で指定してください');

    if nargin < 3 || isempty(centerPos)
        centerPos = [0; 0; 0];
    end
    centerPos = centerPos(:);
    assert(numel(centerPos) == 3, 'cubeGrid: centerPos は [3 x 1] で指定してください');

    axisCoord = linspace(-sideLength / 2, sideLength / 2, nPerAxis);
    [xx, yy, zz] = ndgrid(axisCoord, axisCoord, axisCoord);
    gridPos = [xx(:).'; yy(:).'; zz(:).'] + repmat(centerPos, 1, nPerAxis ^ 3);
end
