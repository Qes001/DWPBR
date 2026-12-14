#ifndef DWPBR_SKIN_PBR_INC
#define DWPBR_SKIN_PBR_INC

// DWPBR 皮肤 PBR 层：沿用衣服着色器（DWPBRCommon / DWPBRClothesBody）的整套 PBR 公式与参数默认值，
// 但基础色用 KKShadersPlus 的 diffuse（已含乳首 / 贴花 / 液体等 KK 原生覆盖层）。
// 注意：_Cutoff / _EmissionIntensity 已由 KKP 自己声明，这里不能重复。
float4 _SSSColor;
float _SSSStrength;
float _Wrap;
float4 _TranslucencyColor;
float _TranslucencyStrength;
float _TranslucencyPower;
float _TranslucencyDistortion;

float4 _SheenColor;
float _SheenStrength;
float _SheenPower;

float4 _RimColor;
float _RimPower;
float _RimStrength;

float _Alpha;
float _AmbientBoost;
float _Brightness;
float _BumpScale;
float _DiffuseIntensity;
float _EnvIntensity;
float _EnvSkyStrength;
float _EnvWeight;
float _Metallic;
float _Reflectivity;
float _ShadowStrength;
float _Smoothness;
float _SpecBoost;
float _SpecIntensity;

float _1st_ShadeColor_Feather;
float _1st_ShadeColor_Step;
float _2nd_ShadeColor_Feather;
float _2nd_ShadeColor_Step;
float _RimLight;
float _RimLight_FeatherOff;
float _RimLight_InsideMask;
float _RimLight_Power;

float3 DWPBR_SkinPBR(float3 albedo, float3 geometricN, float3 normalWS,
                     float3 viewDirWS, float3 lightDirWS, float shadowAtten)
{
    // 与衣服一致：粗糙度 = 1 - 光滑度，F0 由金属度在基础反射率与基础色之间插值
    float3 N = normalize(lerp(geometricN, normalWS, saturate(_BumpScale)));
    float3 V = viewDirWS;
    float3 L = lightDirWS;
    float atten = lerp(1.0, shadowAtten, saturate(_ShadowStrength));
    float3 lightColor = _LightColor0.rgb;

    float NdotL = saturate(dot(N, L));
    float NdotV = saturate(dot(N, V));
    float3 H = normalize(L + V);
    float NdotH = saturate(dot(N, H));
    float VdotH = saturate(dot(V, H));

    float smooth = saturate(_Smoothness);
    float rough = max(1.0 - smooth, 0.03);
    float metal = saturate(_Metallic);
    float3 f0 = lerp(float3(_Reflectivity, _Reflectivity, _Reflectivity), albedo, metal);

    float a2 = rough * rough;
    float d = NdotH * NdotH * (a2 - 1.0) + 1.0;
    float D = a2 / max(3.14159265 * d * d, 1e-5);
    float lv = NdotL * sqrt(NdotV * NdotV * (1.0 - a2) + a2);
    float ll = NdotV * sqrt(NdotL * NdotL * (1.0 - a2) + a2);
    float Vis = 0.5 / max(lv + ll, 1e-5);
    float3 F = f0 + (1.0 - f0) * pow(1.0 - VdotH, 5.0);

    // 直接光：和 dwDirect 完全一致
    float3 spec = D * Vis * F * NdotL * _SpecIntensity * _SpecBoost;
    // 漫反射用轻微包裹，避免轮廓处 NdotL≈0 时只剩极暗环境色、看起来像黑边
    float wrappedNdotL = saturate((dot(N, L) + 0.12) / 1.12);
    float3 diff = albedo * (1.0 - metal) * wrappedNdotL * _DiffuseIntensity;
    float3 col = (diff + spec) * lightColor * atten;

    // 两级明暗分界：调暗部补光的形状，不直接压暗已算好的亮面
    float halfNdl = saturate(dot(N, L) * 0.5 + 0.5);
    float shade1 = smoothstep(_1st_ShadeColor_Step - _1st_ShadeColor_Feather,
                              _1st_ShadeColor_Step + _1st_ShadeColor_Feather, halfNdl);
    float shade2 = smoothstep(_2nd_ShadeColor_Step - _2nd_ShadeColor_Feather,
                              _2nd_ShadeColor_Step + _2nd_ShadeColor_Feather, halfNdl);
    float shadeRatio = lerp(0.5, 1.0, shade1) * lerp(0.8, 1.0, shade2);

    // 暗部补光：背光/阴影侧不再只剩极暗环境色，按 (1-NdotL) 补一层柔和底色
    col += albedo * (1.0 - metal) * (0.22 * (1.0 - NdotL) * shadeRatio);

    // 间接漫反射：AmbientColor + SH * AmbientBoost（衣服默认值 0.07 / 0.075 / 0.1）
    float3 shN = max(ShadeSH9(float4(N, 1.0)), float3(0, 0, 0));
    float3 ambientBase = float3(0.07, 0.075, 0.1);
    col += (ambientBase + shN * _AmbientBoost) * albedo * (1.0 - metal);

    // 环境镜面：SH + 假天空（衣服默认值 0.45/0.5/0.62 与 0.1/0.1/0.12）
    float3 R = reflect(-V, N);
    float skyT = saturate(R.y * 0.5 + 0.5);
    float3 fakeSky = lerp(float3(0.1, 0.1, 0.12), float3(0.45, 0.5, 0.62), skyT) * _EnvSkyStrength;
    float3 shR = max(ShadeSH9(float4(R, 1.0)), float3(0, 0, 0));
    float3 env = (shR + fakeSky) * lerp(1.0, _EnvIntensity, saturate(_EnvWeight));
    float envFres = pow(1.0 - NdotV, 5.0);
    col += env * (f0 + (max(1.0 - rough, f0.r) - f0) * envFres) * _SpecBoost;

    // 织物丝光：和 dwSheen 一致
    float sheenFres = pow(saturate(1.0 - NdotV), max(_SheenPower, 0.5));
    float3 sheenCol = _SheenColor.rgb * sheenFres * (0.35 + 0.65 * NdotL) * _SheenStrength;
    col += sheenCol * (lightColor * atten * 0.5 + shN * 0.5);

    // 边缘光：原有 Rim 参数 + lilToon 风格 RimLight 组
    col += _RimColor.rgb * pow(1.0 - NdotV, max(_RimPower, 0.5)) * _RimStrength;
    float rimLightMask = pow(saturate(1.0 - NdotV), max(_RimLight_Power, 0.01));
    rimLightMask *= saturate(1.0 - _RimLight_FeatherOff * 0.5);
    rimLightMask *= saturate(1.0 - _RimLight_InsideMask);
    col += _RimColor.rgb * (_RimLight * rimLightMask);

    // 血色 / 背光透射：保留参数，默认 0；需要更暖的皮肤时再开
    float wrapTerm = saturate((dot(N, L) + max(_Wrap, 0.0)) / (1.0 + max(_Wrap, 0.001)));
    float terminator = pow(saturate(1.0 - abs(dot(N, L))), 2.0);
    float3 sss = _SSSColor.rgb * (_SSSStrength * terminator * (wrapTerm - NdotL));
    float back = pow(saturate(-dot(N, L)), max(_TranslucencyPower, 1.0));
    float3 trans = back * _TranslucencyStrength * _TranslucencyColor.rgb
                   * (1.0 - 0.6 * _TranslucencyDistortion) * (0.25 + 0.75 * atten);
    col += (sss + trans) * atten;

    // 衣服里的 Brightness 是加在基础色上的，不是乘法
    col += albedo * _Brightness;

    return col;
}

#endif
