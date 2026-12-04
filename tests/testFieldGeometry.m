function testFieldGeometry()
% testFieldGeometry  アレイ配置・軌道・マイク位置組み立て・鏡像音源・グリッドの検証
%
%   乱数を使わず決定的に検証する（Octave/MATLAB 共通）。

    % --- 1) sphericalArrayLayout: 半径・個数・正四面体の重心
    arrayRadius = 0.042;
    for nCapsule = [4 9 16 25]
        capsulePos = sphericalArrayLayout(nCapsule, arrayRadius);
        assert(size(capsulePos, 2) == nCapsule, ...
            sprintf('testFieldGeometry: Q=%d のカプセル数が違う', nCapsule));
        radii = sqrt(sum(capsulePos .^ 2, 1));
        assert(max(abs(radii - arrayRadius)) < 1e-12, ...
            sprintf('testFieldGeometry: Q=%d のカプセルが球面上にない', nCapsule));
    end
    tetra = sphericalArrayLayout(4, arrayRadius);
    assert(norm(sum(tetra, 2)) < 1e-12, ...
        'testFieldGeometry: 正四面体配置の重心が原点でない');
    % 正四面体の任意2点間距離は等しい
    pairDist = [];
    for i = 1:4
        for j = i + 1:4
            pairDist = [pairDist, norm(tetra(:, i) - tetra(:, j))]; %#ok<AGROW>
        end
    end
    assert(max(pairDist) - min(pairDist) < 1e-12, ...
        'testFieldGeometry: 正四面体配置の辺長が等しくない');

    % --- 2) trajectoryLissajous: T=1 は原点、振幅内に収まる、回転行列が正当
    centerOne = trajectoryLissajous(1, 0.18);
    assert(norm(centerOne) < 1e-12, ...
        'testFieldGeometry: T=1 の軌道点が原点でない（静止条件との基準が崩れる）');
    amplitude = 0.18;
    centerPos = trajectoryLissajous(64, amplitude);
    assert(size(centerPos, 2) == 64, 'testFieldGeometry: 軌道点数が違う');
    assert(max(abs(centerPos(:))) <= amplitude + 1e-12, ...
        'testFieldGeometry: 軌道が振幅を超えている');
    [~, rotMat] = trajectoryLissajous(8, amplitude, [2 3 5], true);
    for t = 1:8
        rotT = rotMat(:, :, t);
        assert(max(max(abs(rotT * rotT.' - eye(3)))) < 1e-12, ...
            'testFieldGeometry: 回転行列が直交でない');
        assert(abs(det(rotT) - 1) < 1e-12, ...
            'testFieldGeometry: 回転行列の行列式が1でない');
    end

    % --- 3) buildMicPositions: 列の順序と回転の反映
    capsulePos = sphericalArrayLayout(4, arrayRadius);
    [centerPos, rotMat] = trajectoryLissajous(3, amplitude, [2 3 5], true);
    micPos = buildMicPositions(capsulePos, centerPos, rotMat);
    assert(size(micPos, 2) == 4 * 3, 'testFieldGeometry: マイク位置の個数が違う');
    for t = 1:3
        for q = 1:4
            expected = centerPos(:, t) + rotMat(:, :, t) * capsulePos(:, q);
            actual = micPos(:, (t - 1) * 4 + q);
            assert(norm(actual - expected) < 1e-12, ...
                'testFieldGeometry: マイク位置の並び順または回転の反映が違う');
        end
    end
    % 回転しても各カプセルはアレイ中心から arrayRadius の距離にある
    for t = 1:3
        idx = (t - 1) * 4 + (1:4);
        dists = sqrt(sum((micPos(:, idx) - repmat(centerPos(:, t), 1, 4)) .^ 2, 1));
        assert(max(abs(dists - arrayRadius)) < 1e-12, ...
            'testFieldGeometry: 回転でアレイ半径が変わっている');
    end

    % --- 4) cubeGrid: 点数・範囲・間隔
    gridPos = cubeGrid(0.4, 5);
    assert(size(gridPos, 2) == 125, 'testFieldGeometry: グリッド点数が違う');
    assert(abs(max(gridPos(1, :)) - 0.2) < 1e-12 && abs(min(gridPos(1, :)) + 0.2) < 1e-12, ...
        'testFieldGeometry: グリッド範囲が違う');
    spacing = 0.4 / 4;
    uniqueX = unique(round(gridPos(1, :) * 1e9) / 1e9);
    assert(abs(min(diff(uniqueX)) - spacing) < 1e-9, ...
        'testFieldGeometry: グリッド間隔が違う');

    % --- 5) imageSourceMonopoles: 0次は実音源のみ、反射係数が効く
    srcPos = [1.0; 1.2; 0.8];
    srcAmp = 1.0;
    roomSize = [4.0 3.0 2.6];
    roomOrigin = [-1.0; -1.0; -1.0];
    [imgPos0, imgAmp0] = imageSourceMonopoles(srcPos, srcAmp, roomSize, roomOrigin, 0.7, 0);
    % maxOrder=0 では各軸 parity in {0,1} の 2 通り → 8 個
    assert(size(imgPos0, 2) == 8, ...
        sprintf('testFieldGeometry: maxOrder=0 の鏡像数が 8 でない (%d)', size(imgPos0, 2)));
    % 反射回数 0 のものが実音源そのもの
    realIdx = find(abs(imgAmp0 - srcAmp) < 1e-12);
    assert(isscalar(realIdx) && norm(imgPos0(:, realIdx) - srcPos) < 1e-12, ...
        'testFieldGeometry: 実音源が鏡像列に正しく含まれていない');
    % 反射係数 0 なら実音源だけが残る
    [~, imgAmpZero] = imageSourceMonopoles(srcPos, srcAmp, roomSize, roomOrigin, 0, 1);
    assert(abs(sum(abs(imgAmpZero)) - abs(srcAmp)) < 1e-12, ...
        'testFieldGeometry: reflCoef=0 で鏡像が消えていない');
    % 1次の鏡像は壁に対する鏡映位置にある（x 最小側の壁）
    mirroredX = 2 * roomOrigin(1) - srcPos(1);
    hasMirror = any(abs(imgPos0(1, :) - mirroredX) < 1e-12);
    assert(hasMirror, 'testFieldGeometry: x 最小側の壁の鏡像が見つからない');

    % --- 6) 鏡像音源を使った音場も音源外で Helmholtz を満たす
    waveNumber = 2 * pi * 400 / 343.0;
    [imgPos, imgAmp] = imageSourceMonopoles(srcPos, srcAmp, roomSize, roomOrigin, 0.6, 1);
    probePos = [0.9; 0.4; 0.3];
    hStep = 1e-4;
    centerVal = synthMonopoleField(probePos, imgPos, imgAmp, waveNumber);
    laplacian = 0;
    for axis = 1:3
        stepVec = zeros(3, 1);
        stepVec(axis) = hStep;
        plusVal = synthMonopoleField(probePos + stepVec, imgPos, imgAmp, waveNumber);
        minusVal = synthMonopoleField(probePos - stepVec, imgPos, imgAmp, waveNumber);
        laplacian = laplacian + (plusVal - 2 * centerVal + minusVal) / hStep ^ 2;
    end
    assert(abs(laplacian + waveNumber ^ 2 * centerVal) / (waveNumber ^ 2 * abs(centerVal)) < 1e-4, ...
        'testFieldGeometry: 鏡像音源音場の Helmholtz 残差が大きい');
end
