// ============================================================================
// DWPBRMetal · 金属（金色、铬、拉丝钢、铜、镜面）
// 金属默认 1.0：F0 = 反照率，漫反射基本为 0；环境反射靠 Cube 或场景 SH
// ============================================================================
Shader "DWPBRMetal"
{
    Properties
    {
        _MainTex ("金属贴图 RGB / A", 2D) = "white" {}
        _Color ("染色", Color) = (1,1,1,1)
        _BumpMap ("法线/拉丝贴图", 2D) = "bump" {}
        _BumpScale ("法线强度", Range(0,3)) = 1

        _Alpha ("不透明度", Range(0,1)) = 1
        _UseCutoff ("Alpha 裁剪", Range(0,1)) = 0
        _Cutoff ("裁剪阈值", Range(0,1)) = 0.4

        _Smoothness ("光滑度", Range(0,1)) = 0.8
        _Metallic ("金属度", Range(0,1)) = 1
        _MetallicGlossMap ("金属/光滑图 (R=金属 A=光滑)", 2D) = "white" {}
        _UseMetallicMap ("使用金属/光滑图", Range(0,1)) = 0
        _SpecTint ("金属反射染色", Color) = (1,1,1,1)
        _Reflectivity ("电介质反射率 F0", Range(0,0.2)) = 0.04
        _SpecIntensity ("高光强度", Range(0,3)) = 1
        _DiffuseIntensity ("漫反射强度", Range(0,2)) = 1
        _SpecBoost ("高光增益", Range(0,4)) = 1

        _BrushedStrength ("拉丝各向异性", Range(0,1)) = 0

        _ReflectionTint ("环境反射染色", Color) = (1,1,1,1)
        _EnvCube ("环境反射 Cube", Cube) = "" {}
        _EnvSkyColor ("假天空：上方颜色", Color) = (0.45,0.5,0.62,1)
        _EnvGroundColor ("假天空：下方颜色", Color) = (0.1,0.1,0.12,1)
        _EnvSkyStrength ("假天空强度", Range(0,3)) = 0.5
        _EnvWeight ("环境 Cube 权重", Range(0,1)) = 0
        _EnvIntensity ("环境反射强度", Range(0,4)) = 1
        _MatCap ("MatCap", 2D) = "black" {}
        _MatCapStrength ("MatCap 强度", Range(0,2)) = 0

        _OcclusionMap ("AO 图 R", 2D) = "white" {}
        _UseOcclusionMap ("使用 AO 图", Range(0,1)) = 0
        _EmissionMap ("自发光图", 2D) = "white" {}
        _EmissionColor ("自发光颜色", Color) = (0,0,0,1)
        _EmissionStrength ("自发光强度", Range(0,8)) = 0

        _RimColor ("边缘光颜色", Color) = (0.6,0.7,1,1)
        _RimPower ("边缘光锐度", Range(0.5,8)) = 4
        _RimStrength ("边缘光强度", Range(0,2)) = 0

        _AmbientColor ("环境光底色", Color) = (0.07,0.075,0.1,1)
        _AmbientBoost ("场景 SH 强度", Range(0,3)) = 0.5
        _Brightness ("暗部提亮", Range(0,2)) = 0
        _ShadowStrength ("阴影强度", Range(0,1)) = 1

        _LineColor ("描边颜色", Color) = (0.02,0.02,0.03,1)
        _LineWidth ("描边宽度", Range(0,0.05)) = 0
        _CullMode ("剔除 (0关/1正/2背)", Range(0,2)) = 2
        _ZWriteMode ("写深度", Range(0,1)) = 1
    }

    SubShader
    {
        Tags { "Queue"="Geometry" "RenderType"="Opaque" "IgnoreProjector"="True" }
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
            Blend One Zero

            CGPROGRAM
            #pragma vertex dwVert
            #pragma fragment dwFragMetal
            #pragma target 3.0
            #pragma multi_compile_fwdbase
            #include "DWPBRMetalBody.cginc"
            ENDCG
        }

        Pass
        {
            Name "FORWARD_ADD"
            Tags { "LightMode"="ForwardAdd" }
            Cull [_CullMode]
            ZWrite Off
            ZTest LEqual
            Blend One One

            CGPROGRAM
            #pragma vertex dwVert
            #pragma fragment dwFragMetalAdd
            #pragma target 3.0
            #pragma multi_compile_fwdadd_fullshadows
            #include "DWPBRMetalBody.cginc"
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
