function micPos = buildMicPositions(capsulePos, centerPos, rotMat)
% buildMicPositions  アレイ配置と軌道からグローバル座標のマイク位置を組み立てる
%
%   micPos = buildMicPositions(capsulePos, centerPos)
%   micPos = buildMicPositions(capsulePos, centerPos, rotMat)
%
%   入力:
%       capsulePos - アレイのローカル座標 [3 x Q] [m]（sphericalArrayLayout）
%       centerPos  - アレイ中心のグローバル位置 [3 x T] [m]（trajectoryLissajous）
%       rotMat     - 各スナップショットの回転行列 [3 x 3 x T]（省略時は単位行列）
%
%   出力:
%       micPos - グローバル座標のマイク位置 [3 x (Q*T)] [m]
%                列の順序は（スナップショット t を外、カプセル q を内）で
%                index = (t-1)*Q + q。計測音圧ベクトルも同じ順序で作ること
%
%   式:
%       micPos(:, (t-1)*Q + q) = centerPos(:, t) + rotMat(:, :, t) * capsulePos(:, q)

    assert(size(capsulePos, 1) == 3, 'buildMicPositions: capsulePos は [3 x Q] で指定してください');
    assert(size(centerPos, 1) == 3, 'buildMicPositions: centerPos は [3 x T] で指定してください');

    nCapsule = size(capsulePos, 2);
    nSnapshot = size(centerPos, 2);

    if nargin < 3 || isempty(rotMat)
        rotMat = repmat(eye(3), 1, 1, nSnapshot);
    end
    assert(size(rotMat, 3) == nSnapshot, ...
        'buildMicPositions: rotMat の3次元目が centerPos の列数と一致しません');

    micPos = zeros(3, nCapsule * nSnapshot);
    for t = 1:nSnapshot
        idx = (t - 1) * nCapsule + (1:nCapsule);
        micPos(:, idx) = repmat(centerPos(:, t), 1, nCapsule) + rotMat(:, :, t) * capsulePos;
    end
end
