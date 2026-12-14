// ============================================================================
// DWPBREye · 眼睛
// 视差虹膜 + 眼白/虹膜分色 + 湿感反射 + 可选高光点（加法）
// ============================================================================
Shader "DWPBREye"
{
    Properties
    {
        _MainTex ("眼睛贴图 RGB / A", 2D) = "white" {}
        _Color ("整体染色", Color) = (1,1,1,1)
        _BumpMap ("法线贴图", 2D) = "bump" {}
        _BumpScale ("法线强度", Range(0,3)) = 1

        _ScleraColor ("眼白染色", Color) = (1,1,1,1)
        _IrisMask ("虹膜遮罩 R", 2D) = "white" {}
        _UseIrisMask ("使用虹膜遮罩", Range(0,1)) = 0
        _IrisColor ("虹膜染色", Color) = (1,1,1,1)
        _Parallax ("虹膜视差深度", Range(-0.15,0.15)) = 0

        _Alpha ("不透明度", Range(0,1)) = 1
        _UseCutoff ("Alpha 裁剪", Range(0,1)) = 0
        _Cutoff ("裁剪阈值", Range(0,1)) = 0.3

        _Smoothness ("光滑度", Range(0,1)) = 0.85
        _SpecTint ("高光染色", Color) = (1,1,1,1)
        _Reflectivity ("基础反射率 F0", Range(0,0.2)) = 0.035
        _SpecIntensity ("高光强度", Range(0,3)) = 1.2
        _DiffuseIntensity ("漫反射强度", Range(0,2)) = 1
        _SpecBoost ("高光增益", Range(0,4)) = 1
        _Wetness ("湿感强度", Range(0,4)) = 0.6

        _HighlightTex ("高光点贴图（黑底）", 2D) = "black" {}
        _HighlightColor ("高光点颜色", Color) = (1,1,1,1)
        _HighlightStrength ("高光点强度", Range(0,4)) = 0

        _EnvCube ("环境反射 Cube", Cube) = "" {}
        _EnvSkyColor ("假天空：上方颜色", Color) = (0.45,0.5,0.62,1)
        _EnvGroundColor ("假天空：下方颜色", Color) = (0.1,0.1,0.12,1)
        _EnvSkyStrength ("假天空强度", Range(0,3)) = 0.3
        _EnvWeight ("环境 Cube 权重", Range(0,1)) = 0
        _EnvIntensity ("环境反射强度", Range(0,4)) = 1

        _AmbientColor ("环境光底色", Color) = (0.07,0.075,0.1,1)
        _AmbientBoost ("场景 SH 强度", Range(0,3)) = 1
        _Brightness ("暗部提亮", Range(0,2)) = 0.3
        _ShadowStrength ("阴影强度", Range(0,1)) = 1

        _EmissionMap ("自发光图", 2D) = "white" {}
        _EmissionColor ("自发光颜色", Color) = (0,0,0,1)
        _EmissionStrength ("自发光强度", Range(0,8)) = 0

        _LineColor ("描边颜色", Color) = (0.02,0.02,0.03,1)
        _LineWidth ("描边宽度", Range(0,0.05)) = 0
        _CullMode ("剔除 (0关/1正/2背)", Range(0,2)) = 0
        _ZWriteMode ("写深度", Range(0,1)) = 1
    }

    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        LOD 300

        Pass
        {
            Name "OUTLINE"
            Tags { "LightMode"="Always" }
            Cull Front
            ZWrite On
            ZTest LEqual
            Blend SrcAlpha OneMinusSrcAlpha

            CGPROGRAM
            #pragma vertex dwVertOutline
            #pragma fragment dwFragOutline
            #pragma target 3.0
            #include "DWPBRCommon.cginc"
            ENDCG
        }

        Pass
        {
            Name "FORWARD"
            Tags { "LightMode"="ForwardBase" }
            Cull [_CullMode]
            ZWrite [_ZWriteMode]
            Blend SrcAlpha OneMinusSrcAlpha

            CGPROGRAM
            #pragma vertex dwVert
            #pragma fragment dwFragEye
            #pragma target 3.0
            #pragma multi_compile_fwdbase
            #include "DWPBREyeBody.cginc"
            ENDCG
        }

        Pass
        {
            Name "FORWARD_ADD"
            Tags { "LightMode"="ForwardAdd" }
            Cull [_CullMode]
            ZWrite Off
            ZTest LEqual
            Blend SrcAlpha One

            CGPROGRAM
            #pragma vertex dwVert
            #pragma fragment dwFragEyeAdd
            #pragma target 3.0
            #pragma multi_compile_fwdadd_fullshadows
            #include "DWPBREyeBody.cginc"
            ENDCG
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode"="ShadowCaster" }
            Cull Off
            ZWrite On
            ZTest LEqual
            Offset 1, 1

            CGPROGRAM
            #pragma vertex dwVertShadowCaster
            #pragma fragment dwFragShadowCaster
            #pragma target 3.0
            #pragma multi_compile_shadowcaster
            #include "DWPBRShadowCaster.cginc"
            ENDCG
        }
    }
    Fallback Off
}
