function testRotationFromAxisAngle()
% testRotationFromAxisAngle  Rodrigues の回転行列の性質・向き・既知値を検証
%
%   乱数を使わず決定的に検証する（Octave/MATLAB 共通）。

    % --- 1) 角度 0 は単位行列
    rot = rotationFromAxisAngle([0; 0; 1], 0);
    assert(max(max(abs(rot - eye(3)))) < 1e-14, ...
        'testRotationFromAxisAngle: 角度0が単位行列でない');

    % --- 2) 直交性と det = +1
    testCases = {[0; 0; 1], pi / 4
                 [1; 0; 0], -pi / 3
                 [1; 1; 1], 2 * pi / 3
                 [0.3; -0.7; 0.2], 1.234};
    for i = 1:size(testCases, 1)
        rot = rotationFromAxisAngle(testCases{i, 1}, testCases{i, 2});
        assert(max(max(abs(rot * rot.' - eye(3)))) < 1e-12, ...
            'testRotationFromAxisAngle: 回転行列が直交でない');
        assert(abs(det(rot) - 1) < 1e-12, ...
            'testRotationFromAxisAngle: 行列式が +1 でない');
    end

    % --- 3) 回転軸は不変
    axisVec = [0.3; -0.7; 0.2];
    rot = rotationFromAxisAngle(axisVec, 0.9);
    unitAxis = axisVec / norm(axisVec);
    assert(norm(rot * unitAxis - unitAxis) < 1e-12, ...
        'testRotationFromAxisAngle: 回転軸が不変でない');

    % --- 4) 向きの確認（能動回転・右ねじ）: z 軸まわり +90 度で x -> y
    rot = rotationFromAxisAngle([0; 0; 1], pi / 2);
    rotated = rot * [1; 0; 0];
    assert(norm(rotated - [0; 1; 0]) < 1e-12, ...
        sprintf('testRotationFromAxisAngle: z軸+90度で x->y にならない ([%.3f %.3f %.3f])', rotated));

    % --- 5) 長さが保存される
    vec = [0.4; -1.2; 0.7];
    rot = rotationFromAxisAngle([1; 2; -1], 1.7);
    assert(abs(norm(rot * vec) - norm(vec)) < 1e-12, ...
        'testRotationFromAxisAngle: 長さが保存されない');

    % --- 6) 角度の加法性: R(theta1)*R(theta2) = R(theta1+theta2)（同じ軸）
    axisVec = [1; -2; 0.5];
    r1 = rotationFromAxisAngle(axisVec, 0.4);
    r2 = rotationFromAxisAngle(axisVec, 0.9);
    r3 = rotationFromAxisAngle(axisVec, 1.3);
    assert(max(max(abs(r1 * r2 - r3))) < 1e-12, ...
        'testRotationFromAxisAngle: 同じ軸まわりの角度の加法性が成り立たない');

    % --- 7) 軸の長さに依存しない（内部で正規化される）
    rotUnit = rotationFromAxisAngle([0; 0; 1], 0.6);
    rotLong = rotationFromAxisAngle([0; 0; 17.3], 0.6);
    assert(max(max(abs(rotUnit - rotLong))) < 1e-12, ...
        'testRotationFromAxisAngle: 軸の長さで結果が変わる');

    % --- 8) 小角度の近似: R ≈ I + theta*K（1次）
    smallAngle = 1e-6;
    rot = rotationFromAxisAngle([0; 0; 1], smallAngle);
    expected = eye(3) + smallAngle * [0 -1 0; 1 0 0; 0 0 0];
    assert(max(max(abs(rot - expected))) < 1e-11, ...
        'testRotationFromAxisAngle: 小角度の1次近似と合わない');

    % --- 9) 不正入力の検出
    caughtCount = 0;
    try
        rotationFromAxisAngle([0; 0; 0], 0.5);
    catch
        caughtCount = caughtCount + 1;
    end
    try
        rotationFromAxisAngle([1; 0], 0.5);
    catch
        caughtCount = caughtCount + 1;
    end
    assert(caughtCount == 2, ...
        sprintf('testRotationFromAxisAngle: 不正入力の検出が %d/2 件しかない', caughtCount));
end
