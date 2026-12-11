// ============================================================================
// DWPBR · 眼睛
//
// KK 的眼睛是一块平平的贴片，想要「有球体感」只能在着色器里骗：
//   * 视差（parallax）：按视角在切线空间里偏移 uv，虹膜就"陷"进去了；
//   * 虹膜遮罩：把 Sclera（眼白）与 Iris（虹膜）分开染色；
//   * 湿感：强光滑度 + 掠射高光 + 环境反射；
//   * 高光点：一张可选的黑底高光图，加法叠上去（比靠光照更可控）。
// ============================================================================
#ifndef DWPBR_EYE_BODY_INCLUDED
#define DWPBR_EYE_BODY_INCLUDED

#include "DWPBRCommon.cginc"

sampler2D _IrisMask;
half _UseIrisMask;
half4 _IrisColor;
half4 _ScleraColor;
half _Parallax;
sampler2D _HighlightTex;
half4 _HighlightColor;
half _HighlightStrength;
half _Wetness;

half4 dwFragEye(dwV2F i) : SV_Target
{
    half4 tex = tex2D(_MainTex, i.uv.xy);
    half3 N = dwNormal(i);
    half3 V = normalize(_WorldSpaceCameraPos - i.wP);

    // 视角 → 切线空间（视差偏移用）
    half3 Vt = half3(dot(V, i.wT), dot(V, i.wB), dot(V, i.wN));
    half iris = lerp(1.0, tex2D(_IrisMask, i.uv.zw).r, saturate(_UseIrisMask));

    // 视差：虹膜往视线反方向偏移，看起来是凹进去的
    float2 uv = i.uv.xy - Vt.xy * (_Parallax * iris);
    tex = tex2D(_MainTex, uv);

    half alpha = tex.a * _Color.a * _Alpha;
    if (_UseCutoff > 0.5) clip(alpha - _Cutoff);

    half3 albedo = tex.rgb * _Color.rgb;
    albedo *= lerp(_ScleraColor.rgb, _IrisColor.rgb, iris);

    dwSurface s;
    s.albedo = albedo;
    s.N      = N;
    s.V      = V;
    s.rough  = max(1.0 - _Smoothness, 0.02);
    s.metal  = 0.0;
    s.F0     = half3(_Reflectivity, _Reflectivity, _Reflectivity) * _SpecTint.rgb;
    s.occ    = 1.0;

    half3 L     = normalize(UnityWorldSpaceLightDir(i.wP));
    half  atten = dwShadow(i);

    half3 col = dwDirect(s, L, _LightColor0.rgb, atten);
    col += dwAmbientDiffuse(albedo, N, 0.0, 1.0);
    col += dwEnvSpecular(N, V, s.F0, s.rough, 1.0);

    // 湿感：掠射角上的额外一层
    half wet = pow(saturate(1.0 - saturate(dot(N, V))), 2.5) * max(_Wetness, 0.0);
    col += wet * _SpecTint.rgb * (_LightColor0.rgb * atten * 0.6 + dwSH(N) * 0.4);

    // 眼里的高光点（黑底图，纯加法）
    col += tex2D(_HighlightTex, i.uv.zw).rgb * _HighlightColor.rgb * _HighlightStrength;

    col += albedo * _Brightness;

    return half4(col, alpha);
}

half4 dwFragEyeAdd(dwV2F i) : SV_Target
{
    half3 N = dwNormal(i);
    half3 V = normalize(_WorldSpaceCameraPos - i.wP);
    half3 L = normalize(UnityWorldSpaceLightDir(i.wP));

    dwSurface s;
    s.albedo = tex2D(_MainTex, i.uv.xy).rgb * _Color.rgb;
    s.N = N;
    s.V = V;
    s.rough = max(1.0 - _Smoothness, 0.02);
    s.metal = 0.0;
    s.F0 = half3(_Reflectivity, _Reflectivity, _Reflectivity) * _SpecTint.rgb;
    s.occ = 1.0;

    return half4(dwDirect(s, L, _LightColor0.rgb, dwShadow(i)), 0.0);
}

// 投影通道在 DWPBRShadowCaster.cginc 里（不依赖 AutoLight）

#endif // DWPBR_EYE_BODY_INCLUDED
