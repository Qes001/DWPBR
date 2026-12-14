// ============================================================================
// DWPBR · 头发
//
// 头发不是标准各向同性材质，两件事必须做对：
//   1. 高光是沿发流拉长的：用各向异性 GGX，切线方向 = 发丝方向，并沿法线做偏移（shift）；
//   2. 双层高光：主高光（锐、偏白）+ 次高光（糊、偏材质色），Kajiya-Kay 里的两个瓣。
// ============================================================================
#ifndef DWPBR_HAIR_BODY_INCLUDED
#define DWPBR_HAIR_BODY_INCLUDED

#include "DWPBRCommon.cginc"

sampler2D _EmissionMap;

half _Aniso;
half _HairShift;
half _SecondSpec;
half _SecondShift;
half4 _GradientColor;
half _GradientPower;
half _GradientFlip;
half _LightReduce;
half _SpecReduce;

// 只返回高光项（已经乘过 NdotL）
half3 dwHairSpec(dwSurface s, half3 T, half3 L, half aniso)
{
    half NdotL = saturate(dot(s.N, L));
    half NdotV = saturate(dot(s.N, s.V));
    half3 B = normalize(cross(s.N, T));
    half3 H = normalize(L + s.V);

    half TdotH = dot(T, H);
    half BdotH = dot(B, H);
    half NdotH = saturate(dot(s.N, H));
    half VdotH = saturate(dot(s.V, H));

    half at = clamp(s.rough * (1.0 + aniso), 0.004, 1.0);
    half ab = clamp(s.rough * (1.0 - aniso * 0.85), 0.004, 1.0);

    half  D   = dwD_GGXAniso(NdotH, TdotH, BdotH, at, ab);
    half  Vis = dwV_SmithJoint(NdotV, NdotL, sqrt(at * ab));
    half3 F   = dwF_Schlick(s.F0, VdotH);

    return D * Vis * F * NdotL;
}

half4 dwFragHair(dwV2F i) : SV_Target
{
    half4 tex = tex2D(_MainTex, i.uv.xy);

    half alpha = tex.a * _Color.a * _Alpha;
    if (_UseCutoff > 0.5) clip(alpha - _Cutoff);

    half3 N = dwNormal(i);
    half3 V = normalize(_WorldSpaceCameraPos - i.wP);
    half3 L = normalize(UnityWorldSpaceLightDir(i.wP));
    half  atten = dwShadow(i);
    half3 lightColor = _LightColor0.rgb;

    // 根 → 梢 明暗（发根更暗一点，层次感来源）
    half gT = saturate(lerp(i.uv.zw.y, 1.0 - i.uv.zw.y, saturate(_GradientFlip)));
    half3 grad = lerp(_GradientColor.rgb, half3(1.0, 1.0, 1.0), pow(gT, max(_GradientPower, 0.05)));

    half3 albedo = tex.rgb * _Color.rgb * grad;

    dwSurface s;
    s.albedo = albedo;
    s.N      = N;
    s.V      = V;
    s.rough  = max(1.0 - _Smoothness, 0.06);
    s.metal  = 0.0;
    s.F0     = _SpecTint.rgb * _Reflectivity;
    s.occ    = 1.0;

    half3 T1 = normalize(i.wT + i.wN * _HairShift);
    half3 T2 = normalize(i.wT + i.wN * _SecondShift);

    half3 diff = albedo * saturate(dot(N, L)) * _DiffuseIntensity;
    half3 spec = dwHairSpec(s, T1, L, _Aniso) * _SpecIntensity * _SpecBoost;

    dwSurface s2 = s;
    s2.rough = min(s.rough * 2.4, 0.92);
    s2.F0    = lerp(s.F0, albedo, 0.5);
    spec += dwHairSpec(s2, T2, L, _Aniso * 0.5) * _SecondSpec;

    // 降低光线影响：_LightReduce=1 时把直接光压到 20%，避免浅色头发过曝发白
    half lightScale = lerp(1.0, 0.2, saturate(_LightReduce));
    // 降低反光：_SpecReduce=1 时去掉高光与反射
    half specScale = 1.0 - saturate(_SpecReduce);

    half3 col = (diff + spec * specScale) * lightColor * atten * lightScale;

    col += dwAmbientDiffuse(albedo, N, 0.0, 1.0);
    col += dwEnvSpecular(N, V, s.F0, s.rough, 1.0) * lightScale * specScale;
    col += dwSheen(N, V, L, atten, lightColor) * lightScale * specScale;
    col += dwRim(N, V);
    col += tex2D(_EmissionMap, i.uv.xy).rgb * _EmissionColor.rgb * _EmissionStrength;
    col += albedo * _Brightness;

    return half4(col, alpha);
}

// 附加光：只叠直接光
half4 dwFragHairAdd(dwV2F i) : SV_Target
{
    half4 tex = tex2D(_MainTex, i.uv.xy);
    half3 N = dwNormal(i);
    half3 V = normalize(_WorldSpaceCameraPos - i.wP);
    half3 L = normalize(UnityWorldSpaceLightDir(i.wP));
    half  atten = dwShadow(i);

    half3 albedo = tex.rgb * _Color.rgb;

    dwSurface s;
    s.albedo = albedo;
    s.N = N;
    s.V = V;
    s.rough = max(1.0 - _Smoothness, 0.06);
    s.metal = 0.0;
    s.F0 = _SpecTint.rgb * _Reflectivity;
    s.occ = 1.0;

    half3 T1 = normalize(i.wT + i.wN * _HairShift);
    half3 diff = albedo * saturate(dot(N, L)) * _DiffuseIntensity;
    half3 spec = dwHairSpec(s, T1, L, _Aniso) * _SpecIntensity * _SpecBoost;

    half lightScale = lerp(1.0, 0.2, saturate(_LightReduce));
    half specScale = 1.0 - saturate(_SpecReduce);
    return half4((diff + spec * specScale) * _LightColor0.rgb * atten * lightScale, 0.0);
}

// 投影通道在 DWPBRShadowCaster.cginc 里（不依赖 AutoLight）

#endif // DWPBR_HAIR_BODY_INCLUDED
